// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct MarkdownToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Editor, 1 Preview, 2 HTML
    @State private var input = "# DevToys iOS\n\nA **native** Swift and SwiftUI port with *57* offline tools.\n\n- Fast\n- Private\n- Offline\n"
    @State private var standalone = false
    @State private var html = ""

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        html = markdownToHtml(input, standalone: standalone)
    }

    private func applySymbol(_ prefix: String, block: Bool = false) {
        let e = TextEdit(text: input, start: 0, end: 0)
        let next = block ? toggleLinePrefix(e, prefix: prefix) : TextEdit(text: input + prefix, start: input.count + prefix.count, end: input.count + prefix.count)
        input = next.text
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Editor" : ($0 == 1 ? "Preview" : "HTML") })

            if tab == 0 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Button("H1") { input += "\n# " }
                        Button("H2") { input += "\n## " }
                        Button("Bold") { input += "**bold**" }
                        Button("Italic") { input += "*italic*" }
                        Button("Code") { input += "`code`" }
                        Button("Code block") { input += "\n```swift\n\n```\n" }
                        Button("Link") { input += "[text](https://)" }
                        Button("List") { applySymbol("- ", block: true) }
                        Button("Table") { input += markdownTableSnippet }
                    }
                    .font(.footnote)
                    .buttonStyle(.bordered)
                }
                NumberedTextEditor("Markdown", text: $input, minHeight: 240, identifier: "md_input")
                OutputPanelView(html, label: "HTML", showShare: false, identifier: "md_html_inline")
            } else if tab == 1 {
                let rendered = markdownToHtml(input, standalone: false)
                let stripped = rendered
                    .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .replacingOccurrences(of: "&amp;", with: "&")
                    .replacingOccurrences(of: "&lt;", with: "<")
                    .replacingOccurrences(of: "&gt;", with: ">")
                    .replacingOccurrences(of: "&quot;", with: "\"")
                SlabBox {
                    ScrollView {
                        Text(stripped.isEmpty ? "Markdown preview appears here." : stripped)
                            .font(.body)
                            .foregroundColor(scheme.inkColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(minHeight: 220)
                }
            } else {
                ToggleChip("Standalone HTML document", isOn: $standalone)
                OutputPanelView(html, label: "HTML", fileName: "document.html", identifier: "md_html_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: standalone) { _ in recompute() }
    }
}
