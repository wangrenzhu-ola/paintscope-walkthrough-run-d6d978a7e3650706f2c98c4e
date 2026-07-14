import SwiftUI

struct ScopeItemEditorSheet: View {
    @Environment(\.presentationMode) private var presentationMode

    let evidence: [Evidence]
    let onSave: (ScopeItem) -> Void

    @State private var item: ScopeItem

    init(item: ScopeItem?, evidence: [Evidence], onSave: @escaping (ScopeItem) -> Void) {
        self.evidence = evidence
        self.onSave = onSave
        _item = State(initialValue: item ?? ScopeItem(category: .surface, detail: ""))
    }

    private var canSave: Bool {
        !item.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        item.confidence != .unsupported &&
        (item.origin == .manual || !item.sourceIDs.isEmpty)
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Scope item")) {
                    Picker("Category", selection: $item.category) {
                        ForEach(ScopeCategory.allCases) { category in
                            Text(category.title).tag(category)
                        }
                    }
                    TextEditor(text: $item.detail)
                        .frame(minHeight: 110)
                        .accessibilityLabel("Scope detail")
                    Picker("Confidence", selection: $item.confidence) {
                        ForEach(ScopeConfidence.allCases) { confidence in
                            Text(confidence.title).tag(confidence)
                        }
                    }
                }

                Section(header: Text("Source links"), footer: sourceFooter) {
                    if evidence.isEmpty {
                        Text("No reviewed sources in this room")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(evidence) { source in
                            Button(action: { toggleSource(source.id) }) {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(source.title)
                                            .foregroundColor(.primary)
                                        Text(source.kind.title)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: item.sourceIDs.contains(source.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(FieldPalette.action)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(item.detail.isEmpty ? "Add scope item" : "Edit scope item")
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

    private var sourceFooter: Text {
        if item.origin == .assistedDraft {
            return Text("Assisted items require at least one reviewed source. Unsupported items cannot be confirmed.")
        }
        return Text("Source links are optional for manual items and recommended whenever evidence exists.")
    }

    private func toggleSource(_ id: UUID) {
        if item.sourceIDs.contains(id) {
            item.sourceIDs.removeAll(where: { $0 == id })
        } else {
            item.sourceIDs.append(id)
        }
    }

    private func save() {
        item.detail = item.detail.trimmingCharacters(in: .whitespacesAndNewlines)
        item.modifiedAt = Date()
        onSave(item)
        dismiss()
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}
