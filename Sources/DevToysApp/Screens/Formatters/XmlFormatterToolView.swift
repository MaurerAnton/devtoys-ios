// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct XmlFormatterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "<catalog><book id=\"1\"><title>DevToys</title></book></catalog>"
    @State private var mode = 0 // 0 format, 1 minify, 2 xpath
    @State private var indent = 0 // 0: 2 spaces, 1: 4 spaces, 2: tabs, 3: minify
    @State private var xpath = "//book/@id"
    @State private var output = ""
    @State private var xpathResult: XPathResult?
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        xpathResult = nil
        if mode == 2 {
            xpathResult = evaluateXPath(input, expression: xpath)
            return
        }
        do {
            if mode == 1 {
                output = formatXml(input, indentUnit: nil)
            } else {
                let unit: String
                switch indent {
                case 1: unit = "    "
                case 2: unit = "\t"
                case 3: unit = nil
                default: unit = "  "
                }
                output = try formatXmlOrThrow(input, unit: unit)
            }
        } catch {
            self.error = error.localizedDescription
            output = ""
        }
    }

    private func formatXmlOrThrow(_ text: String, unit: String?) throws -> String {
        let doc = try parseXmlDocument(text)
        return serializeXml(doc, indentUnit: unit)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $mode, title: { $0 == 0 ? "Format" : ($0 == 1 ? "Minify" : "XPath") })
            MonoTextEditor("XML input", text: $input, minHeight: 130, identifier: "xml_input")
            if mode == 0 {
                SegmentedSelector([0, 1, 2, 3], selection: $indent, label: "Indent") { idx in
                    switch idx { case 0: return "2"; case 1: return "4"; case 2: return "Tab"; default: return "Minify" }
                }
            }
            if mode == 2 {
                SingleLineField("XPath 1.0 expression", text: $xpath, placeholder: "//book/@id", identifier: "xml_xpath")
                if let res = xpathResult {
                    if let err = res.error {
                        ErrorBannerView(err)
                    } else {
                        OutputPanelView(res.text, label: res.label, identifier: "xml_xpath_output")
                    }
                }
            } else if let err = error {
                ErrorBannerView(err)
            } else {
                OutputPanelView(output, label: mode == 1 ? "Minified XML" : "Formatted XML", identifier: "xml_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: indent) { _ in recompute() }
        .onChange(of: xpath) { _ in recompute() }
    }
}
