// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct LineToolsToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "banana\napple\ncherry\napple"
    @State private var operation = "Sort"
    @State private var pattern = ""
    @State private var regex = false
    @State private var ignoreCase = false
    @State private var invert = false
    @State private var separator = ", "
    @State private var quote = ""
    @State private var wrap = ""
    @State private var delimiter = ","
    @State private var tabWidth = 4
    @State private var seed: UInt64 = 12345
    @State private var result = LineResult(output: "", inputLines: 0, outputLines: 0, filtered: false)

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        let opts = LineOptions(
            pattern: pattern,
            regex: regex,
            ignoreCase: ignoreCase,
            invert: invert,
            separator: separator,
            quote: quote,
            wrap: wrap,
            delimiter: delimiter,
            tabWidth: tabWidth,
            seed: seed
        )
        result = computeLines(input: input, operation: operation, options: opts)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            NumberedTextEditor("Input", text: $input, minHeight: 130, identifier: "lines_input")
            OptionPickerField("Operation", options: lineOperations.map { $0.0 }, selection: $operation) { key in
                lineOperations.first { $0.0 == key }?.1 ?? key
            }

            if operation == "Filter" {
                SingleLineField(regex ? "Regular expression" : "Text to find", text: $pattern, isError: result.error != nil, identifier: "lines_pattern")
                HStack(spacing: 8) {
                    ToggleChip("Regex", isOn: $regex)
                    ToggleChip("Ignore case", isOn: $ignoreCase)
                    ToggleChip("Invert", isOn: $invert)
                }
            } else if operation == "Shuffle" {
                Button("Shuffle again") {
                    seed = UInt64.random(in: 1...UInt64.max)
                    recompute()
                }
            } else if operation == "Join" {
                SingleLineField("Separator", text: $separator, placeholder: ", ", identifier: "lines_sep")
                OptionPickerField("Wrap", options: lineWraps.map { $0.0 }, selection: $wrap) { k in
                    lineWraps.first { $0.0 == k }?.1 ?? k
                }
                OptionPickerField("Quote", options: lineQuotes.map { $0.0 }, selection: $quote) { k in
                    lineQuotes.first { $0.0 == k }?.1 ?? k
                }
            } else if operation == "Split" {
                SingleLineField("Delimiter", text: $delimiter, placeholder: "Leave empty to split on whitespace", isError: result.error != nil, identifier: "lines_delim")
                ToggleChip("Regex", isOn: $regex)
            } else if operation == "Tabs To Spaces" || operation == "Spaces To Tabs" {
                SegmentedSelector([2, 4, 8], selection: $tabWidth, label: "Tab width") { "\($0)" }
            }

            if let err = result.error {
                ErrorBannerView(err)
            } else {
                OutputPanelView(result.output, label: outputTitle(result), identifier: "lines_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: operation) { _ in recompute() }
        .onChange(of: pattern) { _ in recompute() }
        .onChange(of: regex) { _ in recompute() }
        .onChange(of: ignoreCase) { _ in recompute() }
        .onChange(of: invert) { _ in recompute() }
        .onChange(of: separator) { _ in recompute() }
        .onChange(of: quote) { _ in recompute() }
        .onChange(of: wrap) { _ in recompute() }
        .onChange(of: delimiter) { _ in recompute() }
        .onChange(of: tabWidth) { _ in recompute() }
    }
}
