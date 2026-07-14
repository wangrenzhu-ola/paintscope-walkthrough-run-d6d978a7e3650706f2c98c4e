import SwiftUI

struct WalkthroughDetailView: View {
    @EnvironmentObject private var store: WalkthroughStore

    let walkthroughID: UUID
    @State private var presentedSheet: WalkthroughSheet?
    @State private var shareText: ShareText?

    private var walkthrough: Walkthrough? {
        store.walkthrough(id: walkthroughID)
    }

    var body: some View {
        ZStack {
            FieldPalette.canvas.ignoresSafeArea()
            if let walkthrough = walkthrough {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        WalkthroughHeader(walkthrough: walkthrough)
                        RoomsSection(
                            walkthrough: walkthrough,
                            onAddRoom: presentAddRoom
                        )
                        ScopeNextStepCard(
                            walkthrough: walkthrough,
                            onReview: presentScopeReview,
                            onShare: shareConfirmedScope
                        )
                    }
                    .padding(16)
                }
            } else {
                Text("This walkthrough is no longer available.")
                    .foregroundColor(FieldPalette.secondaryInk)
            }
        }
        .navigationTitle(walkthrough?.title ?? "Walkthrough")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .addRoom:
                AddRoomSheet(walkthroughID: walkthroughID)
            case .scopeReview:
                NavigationView {
                    ScopeReviewView(walkthroughID: walkthroughID)
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
        }
        .sheet(item: $shareText) { value in
            ActivityShareSheet(items: [value.text])
        }
    }

    private func presentAddRoom() {
        presentedSheet = .addRoom
    }

    private func presentScopeReview() {
        presentedSheet = .scopeReview
    }

    private func shareConfirmedScope() {
        guard let walkthrough = walkthrough,
              let text = ScopeEngine.shareText(for: walkthrough) else { return }
        shareText = ShareText(text: text)
    }
}

private enum WalkthroughSheet: String, Identifiable {
    case addRoom
    case scopeReview
    var id: String { rawValue }
}

private struct ShareText: Identifiable {
    let id = UUID()
    let text: String
}

private struct WalkthroughHeader: View {
    let walkthrough: Walkthrough

    private var openQuestionCount: Int {
        walkthrough.rooms.flatMap(\.questions).filter { $0.status == .unresolved }.count
    }

    private var statusText: String {
        if walkthrough.confirmedScope == nil { return "Working draft" }
        return walkthrough.hasUnconfirmedChanges ? "Draft changes" : "Confirmed"
    }

    private var statusColor: Color {
        walkthrough.confirmedScope != nil && !walkthrough.hasUnconfirmedChanges
            ? FieldPalette.action
            : FieldPalette.caution
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                FieldSectionHeader(eyebrow: "On-site scope", title: walkthrough.title)
                Spacer()
                StatusPill(
                    text: statusText,
                    color: statusColor
                )
            }
            if !walkthrough.addressNote.isEmpty {
                Label(walkthrough.addressNote, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundColor(FieldPalette.secondaryInk)
            }
            Divider()
            HStack(spacing: 0) {
                Metric(value: walkthrough.rooms.count, label: "Rooms")
                Divider().frame(height: 38)
                Metric(value: walkthrough.rooms.flatMap(\.evidence).count, label: "Sources")
                Divider().frame(height: 38)
                Metric(value: openQuestionCount, label: "Open")
            }
        }
        .fieldCard()
    }
}

private struct Metric: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(FieldPalette.ink)
            Text(label)
                .font(.caption)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct RoomsSection: View {
    let walkthrough: Walkthrough
    let onAddRoom: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                FieldSectionHeader(eyebrow: "Capture board", title: "Rooms & zones")
                Spacer()
                Button(action: onAddRoom) {
                    Label("Add", systemImage: "plus")
                }
            }
            if walkthrough.rooms.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("No rooms yet")
                        .font(.headline)
                    Text("Add the first room or exterior zone. Assisted drafting stays off until reviewed evidence is selected.")
                        .font(.subheadline)
                        .foregroundColor(FieldPalette.secondaryInk)
                    Button("Add a room", action: onAddRoom)
                        .buttonStyle(SecondaryActionButtonStyle())
                }
                .fieldCard()
            } else {
                ForEach(walkthrough.rooms) { room in
                    NavigationLink(destination: RoomDetailView(walkthroughID: walkthrough.id, roomID: room.id)) {
                        RoomRow(room: room)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }
}

private struct RoomRow: View {
    let room: RoomScope

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(FieldPalette.actionSoft)
                    .frame(width: 48, height: 48)
                Image(systemName: room.kind == .interiorRoom ? "door.left.hand.open" : "house.and.flag")
                    .foregroundColor(FieldPalette.action)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(room.name)
                    .font(.headline)
                    .foregroundColor(FieldPalette.ink)
                Text("\(room.evidence.count) sources · \(room.scopeItems.count) scope items")
                    .font(.caption)
                    .foregroundColor(FieldPalette.secondaryInk)
            }
            Spacer()
            if room.questions.contains(where: { $0.status == .unresolved }) {
                Image(systemName: "questionmark.circle.fill")
                    .foregroundColor(FieldPalette.caution)
                    .accessibilityLabel("Has open decisions")
            }
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .fieldCard()
    }
}

private struct ScopeNextStepCard: View {
    let walkthrough: Walkthrough
    let onReview: () -> Void
    let onShare: () -> Void

    private var title: String {
        if walkthrough.confirmedScope == nil { return "Review and confirm" }
        return walkthrough.hasUnconfirmedChanges ? "Draft changes pending" : "Confirmed scope"
    }

    private var guidance: String {
        if walkthrough.confirmedScope == nil {
            return "Check every source-linked item, resolve or defer open decisions with a reason, then confirm explicitly."
        }
        if walkthrough.hasUnconfirmedChanges {
            return "The saved scope remains unchanged. Review and reconfirm the current draft before it replaces the confirmed version; sharing still uses the prior confirmed snapshot."
        }
        return "The share preview uses the confirmed snapshot, including rooms, preparation, exclusions, and unresolved decisions—never pricing."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FieldSectionHeader(
                eyebrow: "Before leaving",
                title: title
            )
            Text(guidance)
                .font(.subheadline)
                .foregroundColor(FieldPalette.secondaryInk)
            Button(action: onReview) {
                Label("Open scope review", systemImage: "checklist")
            }
            .buttonStyle(PrimaryActionButtonStyle())
            if walkthrough.confirmedScope != nil {
                Button(action: onShare) {
                    Label("Share confirmed scope", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SecondaryActionButtonStyle())
            }
        }
        .fieldCard()
    }
}
