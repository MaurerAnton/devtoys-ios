// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct MainTabView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme

    public var body: some View {
        TabView(selection: $appState.selectedTab) {
            NavigationStack {
                ToolsListView()
            }
            .tabItem {
                Label("Tools", systemImage: "wrench.and.screwdriver")
            }
            .tag(0)
            .accessibilityIdentifier("tab_tools")

            NavigationStack {
                FavoritesListView()
            }
            .tabItem {
                Label("Favorites", systemImage: "star")
            }
            .tag(1)
            .accessibilityIdentifier("tab_favorites")

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
            .tag(2)
            .accessibilityIdentifier("tab_settings")
        }
        .tint(scheme.accentColor)
        .withToastOverlay()
    }
}
