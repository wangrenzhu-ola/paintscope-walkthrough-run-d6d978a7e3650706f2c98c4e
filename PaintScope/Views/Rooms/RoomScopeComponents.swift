import SwiftUI

struct ManualScopeSection: View {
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

struct QuestionsSection: View {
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
