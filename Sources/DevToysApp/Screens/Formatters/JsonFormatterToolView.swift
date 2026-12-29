// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct JsonFormatterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "{\"name\":\"DevToys\",\"tools\":57,\"native\":true}"
    @State private var mode: JsonMode = .format
    @State private var indent: JsonIndent = .two
    @State private var sortKeysOn = false
    @State private var lenient = false
    @State private var result = JsonResult(text: "", tree: nil, notice: nil, error: nil)

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        result = jsonResult(input: input, mode: mode, indent: indent, sort: sortKeysOn, lenient: lenient)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector(JsonMode.allCases, selection: $mode, title: { $0.label })
            MonoTextEditor("JSON input", text: $input, minHeight: 140, identifier: "json_fmt_input")
            if mode == .format {
                SegmentedSelector(JsonIndent.allCases, selection: $indent, label: "Indent") { $0.label }
                HStack(spacing: 10) {
                    ToggleChip("Sort keys", isOn: $sortKeysOn)
                    ToggleChip("Lenient", isOn: $lenient)
                }
            }
            if let err = result.error {
                ErrorBannerView(err)
            } else {
                if let notice = result.notice {
                    NoticeTextView(notice)
                }
                OutputPanelView(result.text, label: mode == .format ? "Formatted JSON" : (mode == .escape ? "Escaped string" : "Unescaped string"), identifier: "json_fmt_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: indent) { _ in recompute() }
        .onChange(of: sortKeysOn) { _ in recompute() }
        .onChange(of: lenient) { _ in recompute() }
    }
}
