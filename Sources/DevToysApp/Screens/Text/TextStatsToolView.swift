// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct TextStatsToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "DevToys brings 57 offline developer tools to iOS."
    @State private var stats = emptyTextStats

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        stats = computeTextStats(input)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Text", text: $input, minHeight: 130, identifier: "stats_input")
            LabeledValueSlab(statRows(stats), identifierPrefix: "stats_row")
            if !stats.topWords.isEmpty {
                OutputPanelView(topWordsText(stats.topWords), label: "Top words", showShare: false, identifier: "stats_top_words")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
    }
}
