import SwiftUI

struct ProjectsView: View {
    @EnvironmentObject private var store: WalkthroughStore
    @State private var presentedSheet: ProjectSheet?

    var body: some View {
        NavigationView {
            ZStack {
                FieldPalette.canvas.ignoresSafeArea()
                if store.walkthroughs.isEmpty {
                    EmptyProjectsView(onCreate: presentCreate)
                } else {
                    List {
                        ForEach(store.walkthroughs) { walkthrough in
                            NavigationLink(destination: WalkthroughDetailView(walkthroughID: walkthrough.id)) {
                                ProjectRow(walkthrough: walkthrough)
                            }
                            .listRowBackground(FieldPalette.paper)
                        }
                        .onDelete(perform: store.delete)
                    }
                    .listStyle(InsetGroupedListStyle())
                }
            }
            .navigationTitle("PaintScope")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: presentCreate) {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("New walkthrough")
                }
            }
            .sheet(item: $presentedSheet) { sheet in
                switch sheet {
                case .create:
                    CreateWalkthroughSheet()
                }
            }
            .alert(isPresented: Binding(
                get: { store.lastError != nil },
                set: { if !$0 { store.lastError = nil } }
            )) {
                Alert(
                    title: Text("Local storage issue"),
                    message: Text(store.lastError ?? "The change could not be saved locally."),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func presentCreate() {
        presentedSheet = .create
    }
}

private enum ProjectSheet: String, Identifiable {
    case create
    var id: String { rawValue }
}

private struct EmptyProjectsView: View {
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(FieldPalette.actionSoft)
                    .frame(width: 64, height: 64)
                Image(systemName: "paintbrush.pointed")
                    .font(.system(size: 29, weight: .semibold))
                    .foregroundColor(FieldPalette.action)
            }
            Text("Start with the first room")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(FieldPalette.ink)
            Text("Create a walkthrough, then keep room photos, dimensions, spoken notes, exclusions, and decisions together. Nothing is uploaded automatically.")
                .font(.body)
                .foregroundColor(FieldPalette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onCreate) {
                Label("Create walkthrough", systemImage: "plus.circle.fill")
            }
            .buttonStyle(PrimaryActionButtonStyle())
        }
        .padding(24)
        .fieldCard()
        .padding(20)
    }
}

private struct ProjectRow: View {
    let walkthrough: Walkthrough

    private var evidenceCount: Int {
        walkthrough.rooms.reduce(0) { $0 + $1.evidence.count }
    }

    private var statusText: String {
        if walkthrough.confirmedScope == nil { return "Draft" }
        return walkthrough.hasUnconfirmedChanges ? "Draft changes" : "Confirmed"
    }

    private var statusColor: Color {
        walkthrough.confirmedScope != nil && !walkthrough.hasUnconfirmedChanges
            ? FieldPalette.action
            : FieldPalette.caution
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(walkthrough.title)
                        .font(.headline)
                        .foregroundColor(FieldPalette.ink)
                    if !walkthrough.addressNote.isEmpty {
                        Text(walkthrough.addressNote)
                            .font(.subheadline)
                            .foregroundColor(FieldPalette.secondaryInk)
                            .lineLimit(1)
                    }
                }
                Spacer()
                StatusPill(
                    text: statusText,
                    color: statusColor
                )
            }
            HStack(spacing: 14) {
                Label("\(walkthrough.rooms.count) rooms", systemImage: "door.left.hand.open")
                Label("\(evidenceCount) sources", systemImage: "paperclip")
            }
            .font(.caption)
            .foregroundColor(FieldPalette.secondaryInk)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
