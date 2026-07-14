import SwiftUI

struct EvidenceEditorSheet: View {
    @Environment(\.presentationMode) private var presentationMode

    let title: String
    let contentLabel: String
    let onSave: (String, String) -> Void

    @State private var evidenceTitle: String
    @State private var content: String

    init(
        title: String,
        initialTitle: String,
        initialContent: String,
        contentLabel: String,
        onSave: @escaping (String, String) -> Void
    ) {
        self.title = title
        self.contentLabel = contentLabel
        self.onSave = onSave
        _evidenceTitle = State(initialValue: initialTitle)
        _content = State(initialValue: initialContent)
    }

    private var canSave: Bool {
        !evidenceTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Source")) {
                    TextField("Source title", text: $evidenceTitle)
                    ZStack(alignment: .topLeading) {
                        if content.isEmpty {
                            Text(contentLabel)
                                .foregroundColor(.secondary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $content)
                            .frame(minHeight: 150)
                    }
                }
                Section(footer: Text("Review and correct this source before selecting it for an assisted request.")) {
                    EmptyView()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func save() {
        onSave(
            evidenceTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            content.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        dismiss()
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}

struct SpeechNoteSheet: View {
    @Environment(\.presentationMode) private var presentationMode
    @StateObject private var recorder = SpeechNoteRecorder()
    @State private var reviewedText = ""

    let onSave: (String) -> Void

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Spoken observation"), footer: Text("The transcript stays local until you review it and explicitly select the saved source for a request.")) {
                    Button(action: toggleRecording) {
                        Label(
                            recorder.isRecording ? "Stop recording" : "Start recording",
                            systemImage: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                        )
                    }
                    if recorder.isRecording {
                        HStack {
                            ProgressView()
                            Text("Listening…")
                        }
                    }
                    ZStack(alignment: .topLeading) {
                        if reviewedText.isEmpty {
                            Text("Review or type the room note")
                                .foregroundColor(.secondary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $reviewedText)
                            .frame(minHeight: 180)
                    }
                    if let error = recorder.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(FieldPalette.caution)
                    }
                }
            }
            .navigationTitle("Spoken note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(reviewedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onReceive(recorder.$transcript) { text in
                if !text.isEmpty { reviewedText = text }
            }
            .onDisappear { recorder.stop() }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func toggleRecording() {
        recorder.isRecording ? recorder.stop() : recorder.start()
    }

    private func save() {
        recorder.stop()
        onSave(reviewedText.trimmingCharacters(in: .whitespacesAndNewlines))
        dismiss()
    }

    private func dismiss() {
        recorder.stop()
        presentationMode.wrappedValue.dismiss()
    }
}
