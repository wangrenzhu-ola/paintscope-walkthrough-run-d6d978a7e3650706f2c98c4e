import SwiftUI

enum ScopeReviewSheet: Identifiable {
    case assistedRequest
    case scopeItem(UUID, UUID)
    case question(UUID, UUID)

    var id: String {
        switch self {
        case .assistedRequest: return "assisted-request"
        case .scopeItem(let room, let item): return "scope-\(room)-\(item)"
        case .question(let room, let question): return "question-\(room)-\(question)"
        }
    }
}

struct ReviewAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

struct ReviewStateCard: View {
    let walkthrough: Walkthrough

    private var previousIDs: Set<UUID> {
        Set(walkthrough.confirmedScope?.rooms.flatMap(\.scopeItems).map(\.id) ?? [])
    }

    private var currentIDs: Set<UUID> {
        Set(walkthrough.rooms.flatMap(\.scopeItems).map(\.id))
    }

    private var editedCount: Int {
        let currentItems = walkthrough.rooms.flatMap(\.scopeItems)
        guard let confirmed = walkthrough.confirmedScope else {
            return currentItems.filter(\.wasEdited).count
        }
        let previous = Dictionary(uniqueKeysWithValues: confirmed.rooms.flatMap(\.scopeItems).map { ($0.id, $0) })
        return currentItems.filter { item in
            guard let oldItem = previous[item.id] else { return false }
            return oldItem != item
        }.count
    }

    private var decisionChangeCount: Int {
        guard let confirmed = walkthrough.confirmedScope else {
            return walkthrough.rooms.flatMap(\.questions).filter { $0.status != .unresolved }.count
        }
        let previous = Dictionary(uniqueKeysWithValues: confirmed.rooms.flatMap(\.questions).map { ($0.id, $0) })
        let current = Dictionary(uniqueKeysWithValues: walkthrough.rooms.flatMap(\.questions).map { ($0.id, $0) })
        return Set(previous.keys).union(current.keys).filter { previous[$0] != current[$0] }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FieldSectionHeader(eyebrow: "Current draft", title: "Change review")
            if walkthrough.confirmedScope == nil {
                Text("This is the first confirmation. Assisted items are labeled, edits stay visible, and deleted items are absent from the current draft.")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.secondaryInk)
            } else {
                HStack(spacing: 14) {
                    DiffMetric(value: currentIDs.subtracting(previousIDs).count, label: "Added")
                    DiffMetric(value: previousIDs.subtracting(currentIDs).count, label: "Removed")
                    DiffMetric(value: editedCount, label: "Edited")
                    DiffMetric(value: decisionChangeCount, label: "Decisions")
                }
                Text("Reconfirming replaces the saved scope snapshot with exactly the current room sections below.")
                    .font(.caption)
                    .foregroundColor(FieldPalette.secondaryInk)
            }
        }
        .fieldCard()
    }
}

private struct DiffMetric: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(FieldPalette.ink)
            Text(label)
                .font(.caption)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(FieldPalette.canvas.opacity(0.72))
        .cornerRadius(8)
    }
}

struct AssistDraftCard: View {
    let walkthrough: Walkthrough
    let onRequest: () -> Void

    private var selectedCount: Int {
        walkthrough.rooms.flatMap(\.evidence).filter(\.isSelectedForCloud).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                FieldSectionHeader(eyebrow: "Optional", title: "Source-linked draft")
                Spacer()
                StatusPill(text: "\(selectedCount) selected", color: FieldPalette.action)
            }
            Text("Review the exact payload and cloud notice before sending selected sources to the configured Kimi-backed service. Manual editing remains available if you cancel or the service fails.")
                .font(.subheadline)
                .foregroundColor(FieldPalette.secondaryInk)
            Button(action: onRequest) {
                Label("Review assisted request", systemImage: "sparkles.rectangle.stack")
            }
            .buttonStyle(SecondaryActionButtonStyle())
            .disabled(walkthrough.rooms.isEmpty)
        }
        .fieldCard()
    }
}

struct ReviewRoomSection: View {
    let room: RoomScope
    let onEditItem: (UUID) -> Void
    let onDeleteItem: (UUID) -> Void
    let onMoveItem: (UUID, Int) -> Void
    let onEditQuestion: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FieldSectionHeader(eyebrow: room.kind.title, title: room.name)
            if room.scopeItems.isEmpty {
                Text("No scope items yet. Return to this room to add them manually, or select reviewed evidence for an assisted draft.")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.secondaryInk)
                    .fieldCard()
            } else {
                ForEach(Array(room.scopeItems.enumerated()), id: \.element.id) { index, item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(item.category.title)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(FieldPalette.action)
                            Spacer()
                            if item.origin == .assistedDraft {
                                StatusPill(text: item.wasEdited ? "Edited assisted" : "Assisted", color: FieldPalette.action)
                            }
                            Menu {
                                Button("Edit", action: { onEditItem(item.id) })
                                Button("Move up", action: { onMoveItem(item.id, -1) })
                                    .disabled(index == 0)
                                Button("Move down", action: { onMoveItem(item.id, 1) })
                                    .disabled(index == room.scopeItems.count - 1)
                                Button("Delete", action: { onDeleteItem(item.id) })
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                        }
                        Text(item.detail)
                            .foregroundColor(FieldPalette.ink)
                        ReviewSourceLinks(sourceIDs: item.sourceIDs, evidence: room.evidence)
                        HStack {
                            Spacer()
                            StatusPill(
                                text: item.confidence.title,
                                color: item.confidence == .certain ? FieldPalette.action : FieldPalette.caution
                            )
                        }
                        .font(.caption)
                        .foregroundColor(FieldPalette.secondaryInk)
                    }
                    .fieldCard()
                }
            }
            if !room.questions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("DECISIONS")
                        .font(.caption)
                        .fontWeight(.bold)
                        .tracking(1.1)
                        .foregroundColor(FieldPalette.secondaryInk)
                    ForEach(room.questions) { question in
                        Button(action: { onEditQuestion(question.id) }) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .top) {
                                    Image(systemName: question.status == .resolved ? "checkmark.circle.fill" : "questionmark.circle.fill")
                                        .foregroundColor(question.status == .resolved ? FieldPalette.action : FieldPalette.caution)
                                    Text(question.text)
                                        .foregroundColor(FieldPalette.ink)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    StatusPill(
                                        text: question.status.title,
                                        color: question.status == .resolved ? FieldPalette.action : FieldPalette.caution
                                    )
                                }
                                ReviewSourceLinks(sourceIDs: question.sourceIDs, evidence: room.evidence)
                            }
                            .fieldCard()
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }
}

private struct ReviewSourceLinks: View {
    let sourceIDs: [UUID]
    let evidence: [Evidence]

    private var linkedSources: [Evidence] {
        evidence.filter { sourceIDs.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if linkedSources.isEmpty {
                Label("No linked source (manual entry)", systemImage: "link.badge.plus")
                    .foregroundColor(FieldPalette.secondaryInk)
            } else {
                ForEach(linkedSources) { source in
                    Label("\(source.kind.title): \(source.title)", systemImage: "link")
                        .foregroundColor(FieldPalette.secondaryInk)
                }
            }
        }
        .font(.caption)
    }
}

struct ConfirmationCard: View {
    let issues: [ScopeValidationIssue]
    let isConfirmed: Bool
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FieldSectionHeader(eyebrow: "Explicit save", title: isConfirmed ? "Replace confirmed scope" : "Confirm this scope")
            if issues.isEmpty {
                Label("Every assisted item is source-linked and no unsupported item is present.", systemImage: "checkmark.seal.fill")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.action)
            } else {
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    Label(issue.description, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundColor(FieldPalette.caution)
                }
            }
            Button(action: onConfirm) {
                Label(isConfirmed ? "Reconfirm current draft" : "Confirm scope", systemImage: "checkmark.circle.fill")
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .disabled(!issues.isEmpty)
            Text("Confirmation creates the saved project snapshot. Assisted output is never saved or shared automatically.")
                .font(.caption)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .fieldCard()
    }
}
