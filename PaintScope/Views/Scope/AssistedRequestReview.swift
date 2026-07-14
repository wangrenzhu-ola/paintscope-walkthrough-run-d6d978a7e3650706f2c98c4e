import SwiftUI

struct AssistedRequestReview: View {
    @Environment(\.presentationMode) private var presentationMode
    @EnvironmentObject private var store: WalkthroughStore

    let walkthroughID: UUID

    @State private var isSending = false
    @State private var errorMessage: String?

    private let service = KimiDraftService()

    private var walkthrough: Walkthrough? {
        store.walkthrough(id: walkthroughID)
    }

    private var preview: DraftRequestPreview? {
        walkthrough.map(ScopeEngine.requestPreview)
    }

    private var selectedCount: Int {
        preview?.rooms.flatMap(\.evidence).count ?? 0
    }

    var body: some View {
        NavigationView {
            ZStack {
                FieldPalette.canvas.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        PrivacyBoundaryCard()
                        SelectionReview(
                            walkthrough: walkthrough,
                            onToggle: toggleSelection
                        )
                        PayloadSummary(preview: preview)
                        if let errorMessage = errorMessage {
                            UnavailableDraftCard(message: errorMessage)
                        }
                        Button(action: send) {
                            if isSending {
                                HStack {
                                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    Text("Requesting source-linked draft…")
                                }
                            } else {
                                Label("Send \(selectedCount) reviewed sources", systemImage: "paperplane.fill")
                            }
                        }
                        .buttonStyle(PrimaryActionButtonStyle())
                        .disabled(selectedCount == 0 || isSending)
                        Text("Canceling, declining cloud processing, or a service error leaves every local source and manual scope item unchanged.")
                            .font(.caption)
                            .foregroundColor(FieldPalette.secondaryInk)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Request review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss)
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func toggleSelection(roomID: UUID, evidenceID: UUID) {
        guard var walkthrough = walkthrough,
              let roomIndex = walkthrough.rooms.firstIndex(where: { $0.id == roomID }),
              let evidenceIndex = walkthrough.rooms[roomIndex].evidence.firstIndex(where: { $0.id == evidenceID }) else { return }
        walkthrough.rooms[roomIndex].evidence[evidenceIndex].isSelectedForCloud.toggle()
        store.update(walkthrough)
        errorMessage = nil
    }

    private func send() {
        guard let walkthrough = walkthrough else { return }
        isSending = true
        errorMessage = nil
        service.requestDraft(for: walkthrough) { result in
            isSending = false
            switch result {
            case .success(let response):
                let updated = ScopeEngine.apply(response, to: walkthrough)
                store.update(updated)
                dismiss()
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }
}

private struct PrivacyBoundaryCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.title2)
                    .foregroundColor(FieldPalette.action)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Cloud processing notice")
                        .font(.headline)
                    Text("Only sources checked below are sent to the configured Kimi-backed service. Photos were re-encoded without original metadata; unselected media and project files stay on this device.")
                        .font(.subheadline)
                        .foregroundColor(FieldPalette.secondaryInk)
                }
            }
            Text("The service is asked for a bounded room-and-source JSON draft. It must not invent dimensions, materials, prices, hazards, or unstated inclusions.")
                .font(.caption)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .fieldCard()
    }
}

private struct SelectionReview: View {
    let walkthrough: Walkthrough?
    let onToggle: (UUID, UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FieldSectionHeader(eyebrow: "Exact payload", title: "Select reviewed sources")
            if let walkthrough = walkthrough, !walkthrough.rooms.isEmpty {
                ForEach(walkthrough.rooms) { room in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(room.name)
                            .font(.headline)
                            .foregroundColor(FieldPalette.ink)
                        if room.evidence.isEmpty {
                            Text("No reviewed evidence")
                                .font(.caption)
                                .foregroundColor(FieldPalette.secondaryInk)
                        } else {
                            ForEach(room.evidence) { evidence in
                                Button(action: { onToggle(room.id, evidence.id) }) {
                                    HStack(alignment: .top, spacing: 10) {
                                        Image(systemName: evidence.isSelectedForCloud ? "checkmark.square.fill" : "square")
                                            .foregroundColor(FieldPalette.action)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(evidence.title)
                                                .foregroundColor(FieldPalette.ink)
                                            Text(evidence.kind == .photo ? "Metadata-stripped JPEG" : evidence.content)
                                                .font(.caption)
                                                .foregroundColor(FieldPalette.secondaryInk)
                                                .lineLimit(2)
                                        }
                                        Spacer()
                                    }
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                    .fieldCard()
                }
            } else {
                Text("Add a room and reviewed evidence before requesting a draft.")
                    .foregroundColor(FieldPalette.secondaryInk)
                    .fieldCard()
            }
        }
    }
}

private struct PayloadSummary: View {
    let preview: DraftRequestPreview?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("REQUEST SUMMARY")
                .font(.caption)
                .fontWeight(.bold)
                .tracking(1.1)
                .foregroundColor(FieldPalette.secondaryInk)
            HStack {
                Label("\(preview?.rooms.count ?? 0) rooms", systemImage: "door.left.hand.open")
                Spacer()
                Label("\(preview?.rooms.flatMap(\.evidence).count ?? 0) sources", systemImage: "paperclip")
            }
            .font(.subheadline)
            .foregroundColor(FieldPalette.ink)
        }
        .fieldCard()
    }
}

private struct UnavailableDraftCard: View {
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Manual path remains available", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundColor(FieldPalette.caution)
            Text(message)
                .font(.subheadline)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .fieldCard()
    }
}
