// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public enum ToolRoute: Hashable {
    case tool(String)
}

public struct ToolsListView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    @State private var collapsedCategories = Set<ToolCategory>()
    @State private var route: [ToolRoute] = []

    private var filteredTools: [DevTool] {
        let q = appState.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            return appState.registry.tools
        }
        return searchTools(appState.registry.tools, query: q)
    }

    private var isSearching: Bool {
        !appState.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var recentToolItems: [DevTool] {
        appState.settings.recentTools.compactMap { appState.registry.toolById($0) }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Search bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(scheme.variantColor)
                    TextField("Search 57 tools…", text: $appState.searchQuery)
                        .foregroundColor(scheme.inkColor)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier("search_field")
                    if !appState.searchQuery.isEmpty {
                        Button {
                            appState.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(scheme.variantColor)
                        }
                        .accessibilityIdentifier("search_clear")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(scheme.surfaceHigh.color)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if !isSearching && !recentToolItems.isEmpty {
                    Text("Recent")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(scheme.variantColor)
                        .padding(.top, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(recentToolItems, id: \.descriptor.id) { tool in
                                NavigationLink(value: ToolRoute.tool(tool.descriptor.id)) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Image(systemName: tool.descriptor.sfSymbol)
                                            .font(.title3)
                                            .foregroundColor(scheme.accentColor)
                                        Text(tool.descriptor.title)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(scheme.inkColor)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .padding(10)
                                    .frame(width: 120, height: 82, alignment: .topLeading)
                                    .background(scheme.slabColor)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(scheme.outlineVariantColor, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("recent_tool_\(tool.descriptor.id)")
                            }
                        }
                    }
                }

                if isSearching {
                    let results = filteredTools
                    if results.isEmpty {
                        Text("No tool matches \"\(appState.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines))\". Try a shorter word or another keyword.")
                            .font(.subheadline)
                            .foregroundColor(scheme.variantColor)
                            .padding(.top, 16)
                            .accessibilityIdentifier("search_empty_state")
                    } else {
                        Text(results.count == 1 ? "1 tool" : "\(results.count) tools")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(scheme.variantColor)
                            .padding(.top, 4)
                        VStack(spacing: 8) {
                            ForEach(results, id: \.descriptor.id) { tool in
                                ToolRowCard(tool: tool)
                            }
                        }
                    }
                } else {
                    ForEach(appState.registry.groupedByCategory(), id: \.0) { category, tools in
                        let expanded = !collapsedCategories.contains(category)
                        SectionHeaderRow(
                            title: category.label,
                            subtitle: "\(tools.count) tools",
                            collapsible: true,
                            isExpanded: expanded,
                            onToggle: {
                                if expanded {
                                    collapsedCategories.insert(category)
                                } else {
                                    collapsedCategories.remove(category)
                                }
                            }
                        )
                        .accessibilityIdentifier("category_header_\(category.rawValue)")
                        if expanded {
                            VStack(spacing: 8) {
                                ForEach(tools, id: \.descriptor.id) { tool in
                                    ToolRowCard(tool: tool)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle("DevToys")
        .navigationDestination(for: ToolRoute.self) { route in
            switch route {
            case .tool(let id):
                ToolHostView(toolId: id)
            }
        }
        .onChange(of: appState.activeToolId) { newValue in
            if let id = newValue {
                route = [.tool(id)]
            }
        }
        .onAppear {
            if let active = appState.activeToolId, appState.registry.toolById(active) != nil {
                route = [.tool(active)]
                appState.activeToolId = nil
            }
        }
    }
}

public struct ToolRowCard: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let tool: DevTool

    private var isFavorite: Bool {
        appState.settings.favoriteTools.contains(tool.descriptor.id)
    }

    public var body: some View {
        HStack(spacing: 0) {
            NavigationLink(value: ToolRoute.tool(tool.descriptor.id)) {
                HStack(spacing: 12) {
                    Image(systemName: tool.descriptor.sfSymbol)
                        .font(.title3)
                        .foregroundColor(scheme.accentColor)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tool.descriptor.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(scheme.inkColor)
                            .lineLimit(1)
                        Text(tool.descriptor.description)
                            .font(.caption)
                            .foregroundColor(scheme.variantColor)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 4)
                }
                .padding(.leading, 12)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tool_row_\(tool.descriptor.id)")

            Button {
                appState.settings.toggleFavorite(tool.descriptor.id)
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .foregroundColor(isFavorite ? scheme.accentColor : scheme.variantColor)
                    .frame(width: 40, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("fav_\(tool.descriptor.id)")
            .padding(.trailing, 4)
        }
        .background(scheme.slabColor)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(scheme.outlineVariantColor, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
