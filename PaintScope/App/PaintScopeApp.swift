import SwiftUI

@main
struct PaintScopeApp: App {
    @StateObject private var store = WalkthroughStore()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environmentObject(store)
                .accentColor(FieldPalette.action)
        }
    }
}

struct AppRootView: View {
    var body: some View {
        TabView {
            ProjectsView()
                .tabItem {
                    Label("Walkthroughs", systemImage: "square.and.pencil")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
    }
}
