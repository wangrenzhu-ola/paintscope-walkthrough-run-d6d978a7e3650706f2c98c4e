import SwiftUI

struct ScopeReviewView: View {
    @Environment(\.presentationMode) private var presentationMode
    @EnvironmentObject private var store: WalkthroughStore

    let walkthroughID: UUID

    @State private var presentedSheet: ScopeReviewSheet?
    @State private var alertMessage: ReviewAlert?

    private var walkthrough: Walkthrough? {
        store.walkthrough(id: walkthroughID)
    }

    var body: some View {
        ZStack {
            FieldPalette.canvas.ignoresSafeArea()
            if let walkthrough = walkthrough {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ReviewStateCard(walkthrough: walkthrough)
                        AssistDraftCard(
                            walkthrough: walkthrough,
                            onRequest: { presentedSheet = .assistedRequest }
                        )
                        ForEach(walkthrough.rooms) { room in
                            ReviewRoomSection(
                                room: room,
                                onEditItem: { presentedSheet = .scopeItem(room.id, $0) },
                                onDeleteItem: { deleteItem(roomID: room.id, itemID: $0) },
                                onMoveItem: { moveItem(roomID: room.id, itemID: $0, offset: $1) },
                                onEditQuestion: { presentedSheet = .question(room.id, $0) }
                            )
                        }
                        ConfirmationCard(
                            issues: ScopeEngine.validationIssues(for: walkthrough),
                            isConfirmed: walkthrough.confirmedScope != nil,
                            onConfirm: confirmScope
                        )
                    }
                    .padding(16)
                }
            } else {
                Text("This walkthrough is no longer available.")
            }
        }
        .navigationTitle("Scope review")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done", action: dismiss)
            }
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .assistedRequest:
                AssistedRequestReview(walkthroughID: walkthroughID)
            case .scopeItem(let roomID, let itemID):
                if let room = walkthrough?.rooms.first(where: { $0.id == roomID }),
                   let item = room.scopeItems.first(where: { $0.id == itemID }) {
                    ScopeItemEditorSheet(item: item, evidence: room.evidence) { saveItem($0, roomID: roomID) }
                }
            case .question(let roomID, let questionID):
                if let room = walkthrough?.rooms.first(where: { $0.id == roomID }),
                   let question = room.questions.first(where: { $0.id == questionID }) {
                    QuestionEditorSheet(question: question) { saveQuestion($0, roomID: roomID) }
                }
            }
        }
        .alert(item: $alertMessage) { alert in
            Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
        }
    }

    private func confirmScope() {
        guard let walkthrough = walkthrough else { return }
        do {
            let confirmed = try ScopeEngine.confirm(walkthrough)
            store.update(confirmed)
            alertMessage = ReviewAlert(
                title: "Scope confirmed",
                message: "The confirmed snapshot is saved locally and ready for the iOS share sheet."
            )
        } catch let error as ConfirmationError {
            alertMessage = ReviewAlert(
                title: "Review needed",
                message: error.issues.map(\.description).joined(separator: "\n")
            )
        } catch {
            alertMessage = ReviewAlert(title: "Could not confirm", message: error.localizedDescription)
        }
    }

    private func saveItem(_ item: ScopeItem, roomID: UUID) {
        mutateRoom(roomID: roomID) { room in
            guard let index = room.scopeItems.firstIndex(where: { $0.id == item.id }) else { return }
            var edited = item
            edited.wasEdited = true
            edited.modifiedAt = Date()
            room.scopeItems[index] = edited
        }
    }

    private func deleteItem(roomID: UUID, itemID: UUID) {
        mutateRoom(roomID: roomID) { $0.scopeItems.removeAll(where: { $0.id == itemID }) }
    }

    private func moveItem(roomID: UUID, itemID: UUID, offset: Int) {
        mutateRoom(roomID: roomID) { room in
            guard let source = room.scopeItems.firstIndex(where: { $0.id == itemID }) else { return }
            let destination = source + offset
            guard room.scopeItems.indices.contains(destination) else { return }
            room.scopeItems.swapAt(source, destination)
        }
    }

    private func saveQuestion(_ question: OpenQuestion, roomID: UUID) {
        mutateRoom(roomID: roomID) { room in
            guard let index = room.questions.firstIndex(where: { $0.id == question.id }) else { return }
            room.questions[index] = question
        }
    }

    private func mutateRoom(roomID: UUID, mutation: (inout RoomScope) -> Void) {
        guard var walkthrough = walkthrough,
              let roomIndex = walkthrough.rooms.firstIndex(where: { $0.id == roomID }) else { return }
        mutation(&walkthrough.rooms[roomIndex])
        store.update(walkthrough)
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}

private enum ScopeReviewSheet: Identifiable {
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

private struct ReviewAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct ReviewStateCard: View {
    let walkthrough: Walkthrough

    private var previousIDs: Set<UUID> {
        Set(walkthrough.confirmedScope?.rooms.flatMap(\.scopeItems).map(\.id) ?? [])
    }

    private var currentIDs: Set<UUID> {
        Set(walkthrough.rooms.flatMap(\.scopeItems).map(\.id))
    }

    private var editedCount: Int {
        walkthrough.rooms.flatMap(\.scopeItems).filter(\.wasEdited).count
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

private struct AssistDraftCard: View {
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

private struct ReviewRoomSection: View {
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
                        HStack {
                            Label("\(item.sourceIDs.count) source\(item.sourceIDs.count == 1 ? "" : "s")", systemImage: "link")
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
                            .fieldCard()
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }
}

private struct ConfirmationCard: View {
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
