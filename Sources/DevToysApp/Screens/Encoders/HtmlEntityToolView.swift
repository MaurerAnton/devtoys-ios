// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct HtmlEntityToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "Caf\u{00E9} & <b>5 > 3</b> \u{2014} \u{00A9}"
    @State private var mode = 0 // 0 encode, 1 decode, 2 find
    @State private var query = ""
    @State private var output = ""
    @State private var results: [(String, String)] = []

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        if mode == 0 {
            output = HtmlEntityCodec.encode(input)
        } else if mode == 1 {
            output = HtmlEntityCodec.decode(input)
        } else {
            results = HtmlEntityCodec.searchEntities(query)
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $mode, title: { $0 == 0 ? "Encode" : ($0 == 1 ? "Decode" : "Find symbols") })
            if mode == 2 {
                SingleLineField("Search symbols or entities", text: $query, placeholder: "euro, hearts, &amp;", identifier: "entity_search")
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    NoticeTextView("Type a symbol or entity name above to search 3,995 named HTML character references.")
                } else if results.isEmpty {
                    NoticeTextView("No entity matches \"\(query)\".")
                } else {
                    Text("\(results.count) results")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(scheme.variantColor)
                    LazyVStack(spacing: 6) {
                        ForEach(Array(results.prefix(200).enumerated()), id: \.offset) { _, item in
                            Button {
                                UIPasteboard.general.string = item.1
                                appState.showToast("Copied \(item.1)")
                            } label: {
                                HStack {
                                    Text(item.0)
                                        .font(.title3)
                                        .foregroundColor(scheme.inkColor)
                                        .frame(width: 44)
                                    Text(item.1)
                                        .font(devToysCodeFont)
                                        .foregroundColor(scheme.accentColor)
                                    Spacer()
                                    Image(systemName: "doc.on.doc")
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                }
                                .padding(10)
                                .background(scheme.slabColor)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else {
                MonoTextEditor("Input", text: $input, minHeight: 130, identifier: "entity_input")
                OutputPanelView(output, label: mode == 0 ? "Encoded HTML" : "Decoded text", identifier: "entity_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: query) { _ in recompute() }
    }
}
