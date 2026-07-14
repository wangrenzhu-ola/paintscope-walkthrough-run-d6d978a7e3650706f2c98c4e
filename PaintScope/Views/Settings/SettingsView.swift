import SwiftUI

struct SettingsView: View {
    @AppStorage(KimiDraftService.endpointKey) private var secureDraftServiceURL = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Privacy boundary")) {
                    NavigationLink(destination: PrivacyDetailsView()) {
                        Label("Data & permissions", systemImage: "lock.shield")
                    }
                    HStack {
                        Label("Project storage", systemImage: "iphone")
                        Spacer()
                        Text("On this device")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Label("Automatic upload", systemImage: "icloud.slash")
                        Spacer()
                        Text("Off")
                            .foregroundColor(.secondary)
                    }
                }

                Section(
                    header: Text("Optional assisted drafting"),
                    footer: Text("For production, configure an HTTPS proxy that injects the Kimi credential server-side. PaintScope never stores or sends a provider API key from the app.")
                ) {
                    TextField("Secure service URL", text: $secureDraftServiceURL)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .accessibilityLabel("Secure assisted draft service URL")
                    if secureDraftServiceURL.isEmpty {
                        Label("Unavailable — manual scope remains active", systemImage: "hand.raised.fill")
                            .font(.footnote)
                            .foregroundColor(FieldPalette.caution)
                    } else if !secureDraftServiceURL.lowercased().hasPrefix("https://") {
                        Label("HTTPS is required", systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundColor(FieldPalette.danger)
                    } else {
                        Label("Configured", systemImage: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundColor(FieldPalette.action)
                    }
                }

                Section(header: Text("About this scope")) {
                    Label("No prices or invoices", systemImage: "dollarsign.slash")
                    Label("No CRM or customer database", systemImage: "person.crop.circle.badge.xmark")
                    Label("No autonomous confirmation", systemImage: "checkmark.shield")
                }
            }
            .navigationTitle("Settings")
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

private struct PrivacyDetailsView: View {
    var body: some View {
        List {
            PrivacyRow(
                symbol: "photo",
                title: "Selected photos",
                detail: "Camera and library access occurs only when you choose a capture action. Saved evidence is re-encoded locally without original image metadata."
            )
            PrivacyRow(
                symbol: "waveform",
                title: "Spoken notes",
                detail: "Microphone and Speech access starts only from the room note recorder. You review and can rewrite the transcript before saving it."
            )
            PrivacyRow(
                symbol: "text.viewfinder",
                title: "Visible text",
                detail: "Apple Vision recognition runs on the selected image. Extracted text is editable evidence and is not selected for cloud use by default."
            )
            PrivacyRow(
                symbol: "sparkles.rectangle.stack",
                title: "Optional Kimi-backed request",
                detail: "Before sending, PaintScope lists the exact selected sources and shows a cloud-processing notice. Unselected sources stay local."
            )
            PrivacyRow(
                symbol: "externaldrive",
                title: "Local persistence",
                detail: "Walkthroughs, room evidence, draft items, source links, and confirmed snapshots are stored in the app's private Application Support directory."
            )
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("Data & permissions")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PrivacyRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundColor(FieldPalette.action)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}
