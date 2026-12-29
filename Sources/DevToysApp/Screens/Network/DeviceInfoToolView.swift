// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import WebKit
import DevToysCore

public struct DeviceInfoToolView: View {
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var sections: [(String, [(String, String)])] = []

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func loadSections() {
        var s = collectIOSDeviceInfo()
        let ua = WKWebView(frame: .zero).value(forKey: "userAgent") as? String ?? "Not available"
        s.append(("WebView", [("User agent", ua)]))
        sections = s
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            HStack(spacing: 8) {
                Button {
                    UIPasteboard.general.string = infoMarkdown(sections)
                } label: {
                    Label("Copy Markdown", systemImage: "doc.on.doc")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                if !sections.isEmpty {
                    ShareSheetButton(items: [infoMarkdown(sections)])
                }
            }
            ForEach(Array(sections.enumerated()), id: \.offset) { idx, section in
                Text(section.0)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(scheme.inkColor)
                    .padding(.top, 8)
                LabeledValueSlab(section.1, identifierPrefix: "device_row_\(idx)")
            }
        }
        .onAppear { loadSections() }
    }
}
