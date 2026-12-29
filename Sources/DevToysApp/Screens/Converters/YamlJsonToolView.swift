// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct YamlJsonToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var toXmlMode = false
    @State private var input = "name: DevToys\ntools: 57\ncategories:\n  - Converters\n  - Generators\n"
    @State private var indent: JsonIndent = .two
    @State private var sortKeys = false
    @State private var splitDocs = false
    @State private var converted = Converted(text: "")

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        if toXmlMode {
            converted = convertJsonToYaml(input: input, indent: indent == .four ? 4 : 2, sort: sortKeys, split: splitDocs)
        } else {
            converted = convertYamlToJson(input: input, indent: indent, sort: sortKeys)
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([false, true], selection: $toXmlMode, title: { $0 ? "JSON \u{2192} YAML" : "YAML \u{2192} JSON" })
            MonoTextEditor(toXmlMode ? "JSON input" : "YAML input", text: $input, minHeight: 140, identifier: "yaml_input")
            HStack(spacing: 10) {
                SegmentedSelector([JsonIndent.two, JsonIndent.four], selection: Binding(
                    get: { indent == .four ? JsonIndent.four : JsonIndent.two },
                    set: { indent = $0 }
                ), label: toXmlMode ? "Spaces" : "Indent") { $0.label }
                ToggleChip("Sort keys", isOn: $sortKeys)
                if toXmlMode {
                    ToggleChip("Split docs", isOn: $splitDocs)
                }
            }
            if let err = converted.error {
                ErrorBannerView(err)
            } else {
                if let notice = converted.notice {
                    NoticeTextView(notice)
                }
                OutputPanelView(converted.text, label: toXmlMode ? "YAML" : "JSON", identifier: "yaml_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                input = t
                toXmlMode = looksLikeJson(t)
            }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: toXmlMode) { _ in recompute() }
        .onChange(of: indent) { _ in recompute() }
        .onChange(of: sortKeys) { _ in recompute() }
        .onChange(of: splitDocs) { _ in recompute() }
    }
}
