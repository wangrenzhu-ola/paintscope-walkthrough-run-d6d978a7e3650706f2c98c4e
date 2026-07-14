import SwiftUI

struct EvidenceSection: View {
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
                    .font(.caption.weight(.semibold))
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
                    .font(.caption.weight(.semibold))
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

    private var symbol: String {
        switch evidence.kind {
        case .photo: return "photo"
        case .transcript: return "waveform"
        case .visibleText: return "text.viewfinder"
        case .dimension: return "ruler"
        }
    }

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
}
