import SwiftUI

struct CreateWalkthroughSheet: View {
    @Environment(\.presentationMode) private var presentationMode
    @EnvironmentObject private var store: WalkthroughStore

    @State private var title = ""
    @State private var addressNote = ""

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Walkthrough")) {
                    TextField("Project title", text: $title)
                        .accessibilityLabel("Project title")
                    TextField("Address note (optional)", text: $addressNote)
                        .accessibilityLabel("Address note")
                }
                Section(footer: Text("Use a recognizable project title. PaintScope does not create customer records or upload this information.")) {
                    EmptyView()
                }
            }
            .navigationTitle("New walkthrough")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create", action: save)
                        .disabled(!canSave)
                }
            }
            .endEditingOnTap()
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func save() {
        store.create(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            addressNote: addressNote.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        dismiss()
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}
