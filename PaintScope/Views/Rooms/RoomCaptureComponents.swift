import SwiftUI
import UIKit

enum RoomSheet: Identifiable {
    case imagePicker(ImageSource)
    case spokenNote
    case dimension
    case evidence(UUID)
    case scopeItem(UUID?)
    case question(UUID?)

    var id: String {
        switch self {
        case .imagePicker(let source): return "image-\(source.rawValue)"
        case .spokenNote: return "spoken-note"
        case .dimension: return "dimension"
        case .evidence(let id): return "evidence-\(id)"
        case .scopeItem(let id): return "scope-\(id?.uuidString ?? "new")"
        case .question(let id): return "question-\(id?.uuidString ?? "new")"
        }
    }
}

enum ImageSource: String {
    case camera
    case photoLibrary

    var uiKitValue: UIImagePickerController.SourceType {
        switch self {
        case .camera: return .camera
        case .photoLibrary: return .photoLibrary
        }
    }
}

enum CaptureKind: CaseIterable {
    case camera
    case library
    case spokenNote
    case dimension

    var title: String {
        switch self {
        case .camera: return "Camera"
        case .library: return "Photo"
        case .spokenNote: return "Speak"
        case .dimension: return "Measure"
        }
    }

    var symbol: String {
        switch self {
        case .camera: return "camera.fill"
        case .library: return "photo.on.rectangle"
        case .spokenNote: return "waveform"
        case .dimension: return "ruler"
        }
    }
}

struct RoomCaptureHeader: View {
    let room: RoomScope

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                FieldSectionHeader(eyebrow: room.kind.title, title: room.name)
                Spacer()
                StatusPill(
                    text: "\(room.evidence.filter(\.isSelectedForCloud).count) selected",
                    color: FieldPalette.action
                )
            }
            Text("Capture locally, review each source, then choose what may be included in one assisted-draft request.")
                .font(.subheadline)
                .foregroundColor(FieldPalette.secondaryInk)
        }
        .fieldCard()
    }
}

struct CaptureActions: View {
    let onSelect: (CaptureKind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ADD EVIDENCE")
                .font(.caption)
                .fontWeight(.bold)
                .tracking(1.1)
                .foregroundColor(FieldPalette.secondaryInk)
            HStack(spacing: 8) {
                ForEach(CaptureKind.allCases, id: \.title) { kind in
                    Button(action: { onSelect(kind) }) {
                        VStack(spacing: 7) {
                            Image(systemName: kind.symbol)
                                .font(.title3)
                            Text(kind.title)
                                .font(.caption)
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(FieldPalette.action)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(FieldPalette.paper)
                        .cornerRadius(10)
                    }
                    .accessibilityLabel("Add \(kind.title) evidence")
                }
            }
        }
    }
}
