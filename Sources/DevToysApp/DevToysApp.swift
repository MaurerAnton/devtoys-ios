// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

@main
struct DevToysApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(appState)
                .environmentObject(appState.settings)
                .environment(\.devtoysScheme, appState.colorScheme)
                .preferredColorScheme(appState.colorScheme.dark ? .dark : .light)
                .onOpenURL { url in
                    handleIncomingURL(url)
                }
        }
    }

    private func handleIncomingURL(_ url: URL) {
        guard url.scheme == "devtoys" else { return }
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let queryItems = components.queryItems {
            for item in queryItems {
                if item.name == "tool", let id = item.value, !id.isEmpty {
                    appState.openTool(id)
                    return
                } else if item.name == "text", let text = item.value {
                    appState.deliverShared(.text(text))
                    return
                }
            }
        }
        if url.host == "tool", let id = url.pathComponents.dropFirst().first {
            appState.openTool(id)
        }
    }
}
