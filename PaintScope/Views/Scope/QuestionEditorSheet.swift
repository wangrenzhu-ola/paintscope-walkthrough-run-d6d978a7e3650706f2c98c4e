import SwiftUI

struct QuestionEditorSheet: View {
    @Environment(\.presentationMode) private var presentationMode

    let onSave: (OpenQuestion) -> Void
    @State private var question: OpenQuestion

    init(question: OpenQuestion?, onSave: @escaping (OpenQuestion) -> Void) {
        self.onSave = onSave
        _question = State(initialValue: question ?? OpenQuestion(text: ""))
    }

    private var canSave: Bool {
        let hasQuestion = !question.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasRequiredResolution = question.status == .unresolved ||
            !question.resolution.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasQuestion && hasRequiredResolution
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Decision")) {
                    TextEditor(text: $question.text)
                        .frame(minHeight: 100)
                        .accessibilityLabel("Open question")
                    Picker("Status", selection: $question.status) {
                        ForEach(QuestionStatus.allCases) { status in
                            Text(status.title).tag(status)
                        }
                    }
                    if question.status != .unresolved {
                        TextField(question.status == .resolved ? "Decision" : "Reason for deferring", text: $question.resolution)
                    }
                }
                if question.status == .deferred {
                    Section(footer: Text("A visible reason is required so the confirmed scope does not hide an unresolved choice.")) {
                        EmptyView()
                    }
                }
            }
            .navigationTitle(question.text.isEmpty ? "Add decision" : "Edit decision")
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
        question.text = question.text.trimmingCharacters(in: .whitespacesAndNewlines)
        question.resolution = question.resolution.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(question)
        dismiss()
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}
