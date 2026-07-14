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
