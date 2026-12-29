// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct UrlEncoderToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode: UrlMode = .component
    @State private var input = "https://example.com/search?q=hello world&lang=en"
    @State private var output = ""
    @State private var parts: UrlParts?
    @State private var notice: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        output = urlEncode(input, mode: mode)
        notice = urlDecodeWarning(output)
        parts = parseUrl(input.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector(UrlMode.allCases, selection: $mode, label: "Mode") { $0.label }
            MonoTextEditor("Input", text: $input, minHeight: 110, identifier: "url_input")
            HStack(spacing: 10) {
                Button("Encode") {
                    output = urlEncode(input, mode: mode)
                    notice = urlDecodeWarning(output)
                    parts = parseUrl(input.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                .buttonStyle(.borderedProminent)
                Button("Decode") {
                    input = urlDecode(input)
                    output = urlEncode(input, mode: mode)
                    notice = urlDecodeWarning(output)
                    parts = parseUrl(input.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                .buttonStyle(.bordered)
                Spacer()
                if input.contains("+") {
                    Button("Decode literal +") {
                        input = urlDecodeLiteralPlus(input)
                        notice = urlDecodeWarning(output)
                        parts = parseUrl(input.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    .font(.caption)
                }
            }
            if let notice = notice {
                NoticeTextView(notice)
            }
            OutputPanelView(output, label: "Encoded URL", identifier: "url_output")

            if let p = parts {
                Text("URL Parts")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(scheme.inkColor)
                var rows: [(String, String)] = [
                    ("Scheme", p.scheme ?? "\u{2013}"),
                    ("Host", p.host ?? "\u{2013}"),
                    ("Port", p.port ?? "\u{2013}"),
                    ("Path", p.path)
                ]
                if let q = p.query, !q.isEmpty { rows.append(("Query", q)) }
                if let f = p.fragment, !f.isEmpty { rows.append(("Fragment", f)) }
                for (k, v) in p.params {
                    rows.append(("Param \(k)", v))
                }
                LabeledValueSlab(rows, identifierPrefix: "url_part")
                if let stripped = Optional(stripTracking(input)), stripped != input {
                    Button("Strip tracking parameters") {
                        input = stripTracking(input)
                        recompute()
                    }
                    .font(.footnote)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                input = t
            }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
    }
}
