// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct FindReplaceToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "The quick brown fox jumps over the lazy dog"
    @State private var find = "the"
    @State private var replace = "a"
    @State private var regex = false
    @State private var ignoreCase = true
    @State private var wholeWord = false
    @State private var multiline = false
    @State private var dotAll = false
    @State private var result = ReplaceResult(text: "", count: 0, highlights: [])

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        let opts = ReplaceOptions(regex: regex, ignoreCase: ignoreCase, wholeWord: wholeWord, multiline: multiline, dotAll: dotAll)
        result = findAndReplace(input, find: find, replace: replace, options: opts)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Text", text: $input, minHeight: 110, identifier: "fr_input")
            SingleLineField("Find", text: $find, identifier: "fr_find")
            SingleLineField(regex ? "Replace with ($1, ${name}, \\n)" : "Replace with", text: $replace, identifier: "fr_replace")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 6)], alignment: .leading, spacing: 6) {
                ToggleChip("Regex", isOn: $regex)
                ToggleChip("Ignore case", isOn: $ignoreCase)
                ToggleChip("Whole word", isOn: $wholeWord)
                if regex {
                    ToggleChip("^$ per line", isOn: $multiline)
                    ToggleChip(". matches newline", isOn: $dotAll)
                }
            }
            if let err = result.error {
                ErrorBannerView(err)
            } else {
                let label: String
                if input.isEmpty || find.isEmpty {
                    label = "Result"
                } else if result.count == 1 {
                    label = "1 match replaced"
                } else {
                    label = "\(result.count) matches replaced"
                }
                OutputPanelView(result.text, label: label, identifier: "fr_output")
                if result.count > 0 {
                    Button {
                        input = result.text
                    } label: {
                        Label("Use result as input", systemImage: "arrow.up.doc")
                    }
                    .font(.footnote)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: find) { _ in recompute() }
        .onChange(of: replace) { _ in recompute() }
        .onChange(of: regex) { _ in recompute() }
        .onChange(of: ignoreCase) { _ in recompute() }
        .onChange(of: wholeWord) { _ in recompute() }
        .onChange(of: multiline) { _ in recompute() }
        .onChange(of: dotAll) { _ in recompute() }
    }
}
