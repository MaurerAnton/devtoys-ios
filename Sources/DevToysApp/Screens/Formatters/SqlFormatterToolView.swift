// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct SqlFormatterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "select u.id, u.name from users u where u.active = 1 order by u.name;"
    @State private var mode = 0 // 0 format, 1 minify
    @State private var indentWidth = 2
    @State private var keywordCase: SqlKeywordCase = .upper
    @State private var output = ""
    @State private var warning: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        warning = hasUnterminatedSql(input) ? "The SQL contains an unclosed string literal or block comment." : nil
        if mode == 0 {
            output = formatSql(input, indentWidth: indentWidth, keywordCase: keywordCase)
        } else {
            output = minifySql(input, keywordCase: keywordCase)
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $mode, title: { $0 == 0 ? "Format" : "Minify" })
            MonoTextEditor("SQL input", text: $input, minHeight: 150, identifier: "sql_input")
            if mode == 0 {
                SegmentedSelector([2, 4], selection: $indentWidth, label: "Indent") { "\($0) spaces" }
            }
            SegmentedSelector(SqlKeywordCase.allCases, selection: $keywordCase, label: "Keywords") { $0.label }
            if let warning = warning {
                NoticeTextView(warning)
            }
            OutputPanelView(output, label: "SQL output", identifier: "sql_output")
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: indentWidth) { _ in recompute() }
        .onChange(of: keywordCase) { _ in recompute() }
    }
}
