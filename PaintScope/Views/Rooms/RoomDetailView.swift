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

private enum RoomSheet: Identifiable {
    case imagePicker(ImageSource)
    case spokenNote
    case dimension
    case evidence(UUID)
    case scopeItem(UUID?)
    case question(UUID?)

    var id: String {
        switch self {
        case .imagePicker(let source): return "image-\(source.rawValue)"
        case .spokenNote: return "spoken-note"
        case .dimension: return "dimension"
        case .evidence(let id): return "evidence-\(id)"
        case .scopeItem(let id): return "scope-\(id?.uuidString ?? "new")"
        case .question(let id): return "question-\(id?.uuidString ?? "new")"
        }
    }
}

private enum ImageSource: String {
    case camera
    case photoLibrary

    var uiKitValue: UIImagePickerController.SourceType {
        switch self {
        case .camera: return .camera
        case .photoLibrary: return .photoLibrary
        }
    }
}

private struct RoomCaptureHeader: View {
    let room: RoomScope

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                FieldSectionHeader(eyebrow: room.kind.title, title: room.name)
                Spacer()
                StatusPill(
                    text: "\(room.evidence.filter(\.isSelectedForCloud).count) selected",
                    color: FieldPalette.action
                )
            }
            Text("Capture locally, review each source, then choose what may be included in one assisted-draft request.")
                .font(.subheadline)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .fieldCard()
    }
}

private enum CaptureKind: CaseIterable {
    case camera
    case library
    case spokenNote
    case dimension

    var title: String {
        switch self {
        case .camera: return "Camera"
        case .library: return "Photo"
        case .spokenNote: return "Speak"
        case .dimension: return "Measure"
        }
    }

    var symbol: String {
        switch self {
        case .camera: return "camera.fill"
        case .library: return "photo.on.rectangle"
        case .spokenNote: return "waveform"
        case .dimension: return "ruler"
        }
    }
}

private struct CaptureActions: View {
    let onSelect: (CaptureKind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ADD EVIDENCE")
                .font(.caption)
                .fontWeight(.bold)
                .tracking(1.1)
                .foregroundColor(FieldPalette.secondaryInk)
            HStack(spacing: 8) {
                ForEach(CaptureKind.allCases, id: \.title) { kind in
                    Button(action: { onSelect(kind) }) {
                        VStack(spacing: 7) {
                            Image(systemName: kind.symbol)
                                .font(.title3)
                            Text(kind.title)
                                .font(.caption)
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(FieldPalette.action)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(FieldPalette.paper)
                        .cornerRadius(10)
                    }
                    .accessibilityLabel("Add \(kind.title) evidence")
                }
            }
        }
    }
}

private struct EvidenceSection: View {
    let room: RoomScope
    let onToggleCloudSelection: (UUID) -> Void
    let onEdit: (Evidence) -> Void
    let onDelete: (Evidence) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FieldSectionHeader(eyebrow: "Source ledger", title: "Reviewed evidence")
            if room.evidence.isEmpty {
                Text("No evidence yet. Photos, notes, visible text, and dimensions stay local until you explicitly select them.")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.secondaryInk)
                    .fieldCard()
            } else {
                ForEach(room.evidence) { evidence in
                    EvidenceCard(
                        evidence: evidence,
                        onToggleCloudSelection: { onToggleCloudSelection(evidence.id) },
                        onEdit: { onEdit(evidence) },
                        onDelete: { onDelete(evidence) }
                    )
                }
            }
        }
    }
}

private struct EvidenceCard: View {
    let evidence: Evidence
    let onToggleCloudSelection: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            EvidenceThumbnail(evidence: evidence)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(evidence.title)
                        .font(.headline)
                        .foregroundColor(FieldPalette.ink)
                    Spacer()
                    Menu {
                        Button("Edit reviewed text", action: onEdit)
                        Button("Delete source", action: onDelete)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundColor(FieldPalette.secondaryInk)
                    }
                    .accessibilityLabel("Source actions")
                }
                Text(evidence.kind.title)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(FieldPalette.action)
                if evidence.kind != .photo {
                    Text(evidence.content.isEmpty ? "No reviewed text" : evidence.content)
                        .font(.subheadline)
                        .foregroundColor(FieldPalette.secondaryInk)
                        .lineLimit(3)
                }
                Button(action: onToggleCloudSelection) {
                    Label(
                        evidence.isSelectedForCloud ? "Selected for request" : "Keep local only",
                        systemImage: evidence.isSelectedForCloud ? "checkmark.circle.fill" : "circle"
                    )
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(evidence.isSelectedForCloud ? FieldPalette.action : FieldPalette.secondaryInk)
                }
                .accessibilityLabel(evidence.isSelectedForCloud ? "Remove from assisted request" : "Select for assisted request")
            }
        }
        .fieldCard()
    }
}

private struct EvidenceThumbnail: View {
    let evidence: Evidence

    var body: some View {
        Group {
            if let image = MediaStore.shared.image(named: evidence.localAssetName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    FieldPalette.actionSoft
                    Image(systemName: symbol)
                        .foregroundColor(FieldPalette.action)
                }
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .accessibilityHidden(true)
    }

    private var symbol: String {
        switch evidence.kind {
        case .photo: return "photo"
        case .transcript: return "waveform"
        case .visibleText: return "text.viewfinder"
        case .dimension: return "ruler"
        }
    }
}

private struct ManualScopeSection: View {
    let room: RoomScope
    let onAdd: () -> Void
    let onEdit: (UUID) -> Void
    let onDelete: (ScopeItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                FieldSectionHeader(eyebrow: "Manual path", title: "Scope items")
                Spacer()
                Button(action: onAdd) { Label("Add", systemImage: "plus") }
            }
            if room.scopeItems.isEmpty {
                Text("Add scope items manually now, or request an assisted draft later. Manual confirmation and sharing remain fully available.")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.secondaryInk)
                    .fieldCard()
            } else {
                ForEach(room.scopeItems) { item in
                    ScopeItemRow(
                        item: item,
                        sourceCount: item.sourceIDs.count,
                        onEdit: { onEdit(item.id) },
                        onDelete: { onDelete(item) }
                    )
                }
            }
        }
    }
}

private struct ScopeItemRow: View {
    let item: ScopeItem
    let sourceCount: Int
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.category.title.uppercased())
                    .font(.caption2)
                    .fontWeight(.bold)
                    .tracking(0.8)
                    .foregroundColor(FieldPalette.action)
                Spacer()
                if item.origin == .assistedDraft {
                    StatusPill(text: item.wasEdited ? "Assisted · Edited" : "Assisted", color: FieldPalette.action)
                }
                Menu {
                    Button("Edit item", action: onEdit)
                    Button("Delete item", action: onDelete)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
            Text(item.detail)
                .font(.body)
                .foregroundColor(FieldPalette.ink)
            HStack {
                Label("\(sourceCount) sources", systemImage: "link")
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

private struct QuestionsSection: View {
    let room: RoomScope
    let onAdd: () -> Void
    let onEdit: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                FieldSectionHeader(eyebrow: "Before leaving", title: "Open decisions")
                Spacer()
                Button(action: onAdd) { Label("Add", systemImage: "plus") }
            }
            if room.questions.isEmpty {
                Text("No open decisions recorded for this room.")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.secondaryInk)
                    .fieldCard()
            } else {
                ForEach(room.questions) { question in
                    Button(action: { onEdit(question.id) }) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: question.status == .resolved ? "checkmark.circle.fill" : "questionmark.circle.fill")
                                .foregroundColor(question.status == .resolved ? FieldPalette.action : FieldPalette.caution)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(question.text)
                                    .font(.body)
                                    .foregroundColor(FieldPalette.ink)
                                    .multilineTextAlignment(.leading)
                                if !question.resolution.isEmpty {
                                    Text(question.resolution)
                                        .font(.caption)
                                        .foregroundColor(FieldPalette.secondaryInk)
                                }
                            }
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
