import SwiftUI

struct AddRoomSheet: View {
    @Environment(\.presentationMode) private var presentationMode
    @EnvironmentObject private var store: WalkthroughStore

    let walkthroughID: UUID
    @State private var name = ""
    @State private var kind = RoomKind.interiorRoom

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Area")) {
                    TextField("Room or zone name", text: $name)
                    Picker("Type", selection: $kind) {
                        ForEach(RoomKind.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }
            }
            .navigationTitle("Add room")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save).disabled(!canSave)
                }
            }
            .endEditingOnTap()
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func save() {
        guard var walkthrough = store.walkthrough(id: walkthroughID) else { return }
        walkthrough.rooms.append(RoomScope(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: kind
        ))
        store.update(walkthrough)
        dismiss()
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}
