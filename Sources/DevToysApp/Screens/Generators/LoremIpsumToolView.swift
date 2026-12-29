// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct LoremIpsumToolView: View {
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var unit: LoremUnit = .paragraphs
    @State private var countText = "3"
    @State private var classic = true
    @State private var format: LoremFormat = .plain
    @State private var output = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func regenerate() {
        error = nil
        guard let n = Int(countText), (1...unit.maxCount).contains(n) else {
            output = ""
            error = "Enter a whole number from 1 to \(unit.maxCount)."
            return
        }
        var rng = SystemRandomNumberGenerator()
        let blocks = loremBlocks(unit: unit, count: n, classic: classic, rng: &rng)
        output = formatLorem(blocks, format: format)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            HStack(spacing: 10) {
                SingleLineField("How many", text: $countText, identifier: "lorem_count")
                OptionPickerField("Unit", options: LoremUnit.allCases, selection: $unit) { $0.label }
            }
            SegmentedSelector(LoremFormat.allCases, selection: $format, label: "Output") { $0.label }
            ToggleChip("Start with \"Lorem ipsum\"", isOn: $classic)
            Button {
                regenerate()
            } label: {
                Label("Regenerate", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("lorem_regenerate")

            if let err = error {
                ErrorBannerView(err)
            } else if !output.isEmpty {
                let words = output.split(whereSeparator: { $0.isWhitespace }).count
                OutputPanelView(output, label: "Text \u{00B7} \(words) words \u{00B7} \(output.count) chars", identifier: "lorem_output")
            }
        }
        .onAppear { regenerate() }
        .onChange(of: countText) { _ in regenerate() }
        .onChange(of: unit) { _ in regenerate() }
        .onChange(of: format) { _ in regenerate() }
        .onChange(of: classic) { _ in regenerate() }
    }
}
