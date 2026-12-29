// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct XmlJsonToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var toXmlMode = false
    @State private var input = "<catalog><book id=\"1\"><title>DevToys</title></book></catalog>"
    @State private var rootName = "root"
    @State private var converted = Converted(text: "")

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        converted = convertXmlJson(input, toXml: toXmlMode, rootName: rootName.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([false, true], selection: $toXmlMode, title: { $0 ? "JSON \u{2192} XML" : "XML \u{2192} JSON" })
            MonoTextEditor(toXmlMode ? "JSON input" : "XML input", text: $input, minHeight: 140, identifier: "xmljson_input")
            if toXmlMode {
                SingleLineField("Root element name", text: $rootName, placeholder: "root", identifier: "xmljson_root")
            }
            if let err = converted.error {
                ErrorBannerView(err)
            } else {
                if let notice = converted.notice {
                    NoticeTextView(notice)
                }
                OutputPanelView(converted.text, label: toXmlMode ? "XML" : "JSON", identifier: "xmljson_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                input = t
                toXmlMode = looksLikeJson(t)
            }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: toXmlMode) { _ in recompute() }
        .onChange(of: rootName) { _ in recompute() }
    }
}
