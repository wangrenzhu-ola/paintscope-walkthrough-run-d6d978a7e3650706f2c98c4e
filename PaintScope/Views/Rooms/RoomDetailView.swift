import SwiftUI
import UIKit

struct RoomDetailView: View {
    @EnvironmentObject private var store: WalkthroughStore

    let walkthroughID: UUID
    let roomID: UUID

    @State private var presentedSheet: RoomSheet?
    @State private var captureError: String?

    private var room: RoomScope? {
        store.walkthrough(id: walkthroughID)?.rooms.first(where: { $0.id == roomID })
    }

    var body: some View {
        ZStack {
            FieldPalette.canvas.ignoresSafeArea()
            if let room = room {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        RoomCaptureHeader(room: room)
                        CaptureActions(onSelect: presentCapture)
                        EvidenceSection(
                            room: room,
                            onToggleCloudSelection: toggleCloudSelection,
                            onEdit: presentEvidenceEditor,
                            onDelete: deleteEvidence
                        )
                        ManualScopeSection(
                            room: room,
                            onAdd: { presentedSheet = .scopeItem(nil) },
                            onEdit: { presentedSheet = .scopeItem($0) },
                            onDelete: deleteScopeItem
                        )
                        QuestionsSection(
                            room: room,
                            onAdd: { presentedSheet = .question(nil) },
                            onEdit: { presentedSheet = .question($0) }
                        )
                    }
                    .padding(16)
                }
            } else {
                Text("This room is no longer available.")
            }
        }
        .navigationTitle(room?.name ?? "Room")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .imagePicker(let source):
                ImagePicker(sourceType: source.uiKitValue, onPick: addPhoto)
            case .spokenNote:
                SpeechNoteSheet(onSave: addSpokenNote)
            case .dimension:
                EvidenceEditorSheet(
                    title: "Manual dimension",
                    initialTitle: "Dimension",
                    initialContent: "",
                    contentLabel: "Measurement and location",
                    onSave: { title, content in addTextEvidence(kind: .dimension, title: title, content: content) }
                )
            case .evidence(let evidenceID):
                if let evidence = room?.evidence.first(where: { $0.id == evidenceID }) {
                    EvidenceEditorSheet(
                        title: "Review source",
                        initialTitle: evidence.title,
                        initialContent: evidence.content,
                        contentLabel: evidence.kind == .transcript ? "Reviewed transcript" : "Reviewed text",
                        onSave: { title, content in updateEvidence(evidenceID, title: title, content: content) }
                    )
                }
            case .scopeItem(let itemID):
                ScopeItemEditorSheet(
                    item: itemID.flatMap { id in room?.scopeItems.first(where: { $0.id == id }) },
                    evidence: room?.evidence ?? [],
                    onSave: saveScopeItem
                )
            case .question(let questionID):
                QuestionEditorSheet(
                    question: questionID.flatMap { id in room?.questions.first(where: { $0.id == id }) },
                    onSave: saveQuestion
                )
            }
        }
        .alert(isPresented: Binding(
            get: { captureError != nil },
            set: { if !$0 { captureError = nil } }
        )) {
            Alert(
                title: Text("Capture unavailable"),
                message: Text(captureError ?? "The capture could not be completed."),
                dismissButton: .default(Text("OK"))
            )
        }
    }

    private func presentCapture(_ capture: CaptureKind) {
        switch capture {
        case .camera:
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                presentedSheet = .imagePicker(.camera)
            } else {
                captureError = "A camera is not available. Choose a photo or continue with manual evidence."
            }
        case .library:
            presentedSheet = .imagePicker(.photoLibrary)
        case .spokenNote:
            presentedSheet = .spokenNote
        case .dimension:
            presentedSheet = .dimension
        }
    }

    private func addPhoto(_ image: UIImage) {
        do {
            let name = try MediaStore.shared.saveMetadataStrippedImage(image)
            let photo = Evidence(
                kind: .photo,
                title: "Room photo",
                content: "Metadata-stripped local photo",
                localAssetName: name,
                isSelectedForCloud: false
            )
            mutateRoom { $0.evidence.append(photo) }
            VisionTextService.recognizeText(in: image) { result in
                if case .success(let text) = result,
                   !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    addTextEvidence(
                        kind: .visibleText,
                        title: "Visible text from photo",
                        content: text,
                        selected: false
                    )
                }
            }
        } catch {
            captureError = "The selected photo could not be saved locally."
        }
    }

    private func addSpokenNote(_ text: String) {
        addTextEvidence(kind: .transcript, title: "Reviewed spoken note", content: text)
    }

    private func addTextEvidence(
        kind: EvidenceKind,
        title: String,
        content: String,
        selected: Bool = false
    ) {
        let evidence = Evidence(
            kind: kind,
            title: title,
            content: content,
            isSelectedForCloud: selected
        )
        mutateRoom { $0.evidence.append(evidence) }
    }

    private func presentEvidenceEditor(_ evidence: Evidence) {
        presentedSheet = .evidence(evidence.id)
    }

    private func updateEvidence(_ evidenceID: UUID, title: String, content: String) {
        mutateRoom { room in
            guard let index = room.evidence.firstIndex(where: { $0.id == evidenceID }) else { return }
            room.evidence[index].title = title
            room.evidence[index].content = content
        }
    }

    private func toggleCloudSelection(_ evidenceID: UUID) {
        mutateRoom { room in
            guard let index = room.evidence.firstIndex(where: { $0.id == evidenceID }) else { return }
            room.evidence[index].isSelectedForCloud.toggle()
        }
    }

    private func deleteEvidence(_ evidence: Evidence) {
        MediaStore.shared.remove(name: evidence.localAssetName)
        mutateRoom { room in
            room.evidence.removeAll(where: { $0.id == evidence.id })
            room.scopeItems = room.scopeItems.map { item in
                var updated = item
                updated.sourceIDs.removeAll(where: { $0 == evidence.id })
                if updated.origin == .assistedDraft && updated.sourceIDs.isEmpty {
                    updated.confidence = .unsupported
                }
                return updated
            }
        }
    }

    private func saveScopeItem(_ item: ScopeItem) {
        mutateRoom { room in
            if let index = room.scopeItems.firstIndex(where: { $0.id == item.id }) {
                var edited = item
                edited.wasEdited = true
                edited.modifiedAt = Date()
                room.scopeItems[index] = edited
            } else {
                room.scopeItems.append(item)
            }
        }
    }

    private func deleteScopeItem(_ item: ScopeItem) {
        mutateRoom { $0.scopeItems.removeAll(where: { $0.id == item.id }) }
    }

    private func saveQuestion(_ question: OpenQuestion) {
        mutateRoom { room in
            if let index = room.questions.firstIndex(where: { $0.id == question.id }) {
                room.questions[index] = question
            } else {
                room.questions.append(question)
            }
        }
    }

    private func mutateRoom(_ mutation: (inout RoomScope) -> Void) {
        guard var walkthrough = store.walkthrough(id: walkthroughID),
              let roomIndex = walkthrough.rooms.firstIndex(where: { $0.id == roomID }) else { return }
        mutation(&walkthrough.rooms[roomIndex])
        store.update(walkthrough)
    }
}
