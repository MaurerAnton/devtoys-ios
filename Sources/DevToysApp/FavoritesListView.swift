// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct FavoritesListView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme

    private var favoriteTools: [DevTool] {
        appState.registry.tools.filter { appState.settings.favoriteTools.contains($0.descriptor.id) }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if favoriteTools.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "star")
                            .font(.system(size: 40))
                            .foregroundColor(scheme.variantColor)
                        Text("No favorites yet")
                            .font(.headline)
                            .foregroundColor(scheme.inkColor)
                        Text("Tap the star on any tool to keep it here for quick access.")
                            .font(.subheadline)
                            .foregroundColor(scheme.variantColor)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 64)
                    .accessibilityIdentifier("favorites_empty")
                } else {
                    ForEach(favoriteTools, id: \.descriptor.id) { tool in
                        ToolRowCard(tool: tool)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle("Favorites")
        .navigationDestination(for: ToolRoute.self) { route in
            switch route {
            case .tool(let id):
                ToolHostView(toolId: id)
            }
        }
    }
}
