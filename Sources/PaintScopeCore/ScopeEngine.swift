import Foundation

public enum ScopeValidationIssue: Equatable, CustomStringConvertible {
    case noRooms
    case noScopeItems
    case blankItem(room: String)
    case unsupportedItem(room: String)
    case assistedItemMissingSource(room: String)
    case unresolvedQuestionMissingReason(room: String)

    public var description: String {
        switch self {
        case .noRooms:
            return "Add at least one room or exterior zone."
        case .noScopeItems:
            return "Add at least one scope item."
        case .blankItem(let room):
            return "\(room) contains a blank scope item."
        case .unsupportedItem(let room):
            return "\(room) contains an unsupported item. Edit or remove it before confirming."
        case .assistedItemMissingSource(let room):
            return "\(room) contains an assisted item without a source."
        case .unresolvedQuestionMissingReason(let room):
            return "\(room) has a deferred question without a reason."
        }
    }
}

public enum ScopeEngine {
    private static let commercialClaimPattern = #"(?i)([$€£¥]|\b(price|pricing|cost|quote|estimate|invoice|subtotal|total)\b)"#
    private static let numericClaimExpression = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z])\d+(?:[.,]\d+)?(?![A-Za-z])"#
    )

    public static func requestPreview(for walkthrough: Walkthrough) -> DraftRequestPreview {
        let rooms = walkthrough.rooms.compactMap { room -> DraftRequestRoom? in
            let evidence = room.evidence
                .filter(\.isSelectedForCloud)
                .map {
                    DraftRequestEvidence(
                        evidenceID: $0.id,
                        kind: $0.kind,
                        reviewedText: $0.kind == .photo ? "" : $0.content,
                        localAssetName: $0.kind == .photo ? $0.localAssetName : nil
                    )
                }
            guard !evidence.isEmpty else { return nil }
            return DraftRequestRoom(roomID: room.id, roomName: room.name, evidence: evidence)
        }
        return DraftRequestPreview(
            walkthroughID: walkthrough.id,
            projectTitle: walkthrough.title,
            rooms: rooms
        )
    }

    public static func apply(_ response: AssistedDraftResponse, to walkthrough: Walkthrough) -> Walkthrough {
        var updated = walkthrough
        for roomDraft in response.rooms {
            guard let roomIndex = updated.rooms.firstIndex(where: { $0.id == roomDraft.roomID }) else {
                continue
            }
            updated.rooms[roomIndex].scopeItems.append(contentsOf: roomDraft.items)
            updated.rooms[roomIndex].questions.append(contentsOf: roomDraft.questions)
        }
        updated.updatedAt = Date()
        return updated
    }

    public static func responseIsSourceLinkedAndBounded(
        _ response: AssistedDraftResponse,
        preview: DraftRequestPreview
    ) -> Bool {
        let previewRooms = Dictionary(uniqueKeysWithValues: preview.rooms.map { ($0.roomID, $0) })
        let responseRoomIDs = response.rooms.map(\.roomID)
        guard !responseRoomIDs.isEmpty,
              Set(responseRoomIDs).count == responseRoomIDs.count,
              Set(responseRoomIDs) == Set(previewRooms.keys) else { return false }

        return response.rooms.allSatisfy { room in
            guard let previewRoom = previewRooms[room.roomID],
                  !room.items.isEmpty || !room.questions.isEmpty else { return false }
            let evidenceByID = Dictionary(uniqueKeysWithValues: previewRoom.evidence.map { ($0.evidenceID, $0) })
            let validEvidenceIDs = Set(evidenceByID.keys)

            let itemsAreValid = room.items.allSatisfy { item in
                !item.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                !item.sourceIDs.isEmpty &&
                Set(item.sourceIDs).isSubset(of: validEvidenceIDs) &&
                item.confidence != .unsupported &&
                item.origin == .assistedDraft &&
                claimsAreBounded(item.detail, sourceIDs: item.sourceIDs, evidenceByID: evidenceByID)
            }
            let questionsAreValid = room.questions.allSatisfy { question in
                !question.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                !question.sourceIDs.isEmpty &&
                Set(question.sourceIDs).isSubset(of: validEvidenceIDs) &&
                question.status == .unresolved &&
                question.resolution.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                !containsCommercialClaim(question.text)
            }
            return itemsAreValid && questionsAreValid
        }
    }

    public static func validationIssues(for walkthrough: Walkthrough) -> [ScopeValidationIssue] {
        guard !walkthrough.rooms.isEmpty else { return [.noRooms] }
        var issues: [ScopeValidationIssue] = []
        if walkthrough.rooms.allSatisfy({ $0.scopeItems.isEmpty }) {
            issues.append(.noScopeItems)
        }
        for room in walkthrough.rooms {
            if room.scopeItems.contains(where: { $0.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                issues.append(.blankItem(room: room.name))
            }
            if room.scopeItems.contains(where: { $0.confidence == .unsupported }) {
                issues.append(.unsupportedItem(room: room.name))
            }
            if room.scopeItems.contains(where: { $0.origin == .assistedDraft && $0.sourceIDs.isEmpty }) {
                issues.append(.assistedItemMissingSource(room: room.name))
            }
            if room.questions.contains(where: {
                $0.status == .deferred && $0.resolution.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }) {
                issues.append(.unresolvedQuestionMissingReason(room: room.name))
            }
        }
        return issues
    }

    public static func confirm(_ walkthrough: Walkthrough, at date: Date = Date()) throws -> Walkthrough {
        let issues = validationIssues(for: walkthrough)
        guard issues.isEmpty else {
            throw ConfirmationError(issues: issues)
        }
        var confirmed = walkthrough
        confirmed.confirmedScope = ConfirmedScope(confirmedAt: date, rooms: walkthrough.rooms)
        confirmed.updatedAt = date
        return confirmed
    }

    public static func shareText(for walkthrough: Walkthrough) -> String? {
        guard let confirmed = walkthrough.confirmedScope else { return nil }
        var lines = [walkthrough.title, "Confirmed painting scope", ""]
        for room in confirmed.rooms {
            lines.append(room.name.uppercased())
            for category in ScopeCategory.allCases {
                let items = room.scopeItems.filter { $0.category == category }
                guard !items.isEmpty else { continue }
                lines.append(category.title + ":")
                lines.append(contentsOf: items.map { "• " + $0.detail })
            }
            let open = room.questions.filter { $0.status != .resolved }
            if !open.isEmpty {
                lines.append("Open decisions:")
                lines.append(contentsOf: open.map {
                    let suffix = $0.status == .deferred && !$0.resolution.isEmpty ? " — Deferred: \($0.resolution)" : ""
                    return "• " + $0.text + suffix
                })
            }
            lines.append("")
        }
        lines.append("Prepared from reviewed walkthrough evidence. No pricing is included.")
        return lines.joined(separator: "\n")
    }

    private static func claimsAreBounded(
        _ detail: String,
        sourceIDs: [UUID],
        evidenceByID: [UUID: DraftRequestEvidence]
    ) -> Bool {
        guard !containsCommercialClaim(detail) else { return false }
        let claimedNumbers = numbers(in: detail)
        guard !claimedNumbers.isEmpty else { return true }
        let reviewedNumbers = Set(
            sourceIDs
                .compactMap { evidenceByID[$0]?.reviewedText }
                .flatMap(numbers)
        )
        return claimedNumbers.isSubset(of: reviewedNumbers)
    }

    private static func containsCommercialClaim(_ text: String) -> Bool {
        text.range(of: commercialClaimPattern, options: .regularExpression) != nil
    }

    private static func numbers(in text: String) -> Set<String> {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let string = text as NSString
        return Set(numericClaimExpression.matches(in: text, range: range).map {
            string.substring(with: $0.range)
        })
    }
}

public struct ConfirmationError: Error, Equatable {
    public var issues: [ScopeValidationIssue]

    public init(issues: [ScopeValidationIssue]) {
        self.issues = issues
    }
}
