import SwiftUI

@main
struct GatewayDNSApp: App {
    @StateObject private var model = GatewayDNSModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .task {
                    model.refresh()
                }
                .preferredAppFrame()
        }

#if os(macOS)
        Settings {
            SettingsView()
                .environmentObject(model)
                .frame(width: 460)
                .padding()
        }
#endif
    }
}

private extension View {
    @ViewBuilder
    func preferredAppFrame() -> some View {
#if os(macOS)
        frame(minWidth: 420, minHeight: 520)
#else
        self
#endif
    }
}
