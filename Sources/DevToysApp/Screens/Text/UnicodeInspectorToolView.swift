// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct UnicodeInspectorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Inspect, 1 Normalize, 2 ASCII table
    @State private var input = "pay\u{200B}pal \u{0430}pple"
    @State private var inspection = UnicodeInspection.empty
    @State private var normRows: [(String, String)] = []

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        inspection = inspectUnicode(input)
        normRows = normalizationRows(input)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Inspect" : ($0 == 1 ? "Normalize" : "ASCII table") })
            if tab == 0 {
                MonoTextEditor("Text", text: $input, minHeight: 90, identifier: "uni_input")
                let count = inspection.codePoints.count
                NoticeTextView(count == 1 ? "1 code point" : "\(count) code points")
                if inspection.suspiciousCount > 0 {
                    HStack {
                        ErrorBannerView("\(inspection.suspiciousCount) invisible or direction-changing character\(inspection.suspiciousCount == 1 ? "" : "s"), highlighted below.")
                        Button("Remove") {
                            input = removeInvisible(input)
                            recompute()
                        }
                        .font(.footnote)
                    }
                }
                if inspection.scripts.count > 1 {
                    let mixed = !inspection.mixedScripts.isEmpty
                    if mixed {
                        ErrorBannerView("Mixed scripts in one word: \(inspection.mixedScripts.joined(separator: ", ")). Look-alike letters may differ.")
                    } else {
                        NoticeTextView("Scripts: \(inspection.scripts.joined(separator: ", "))")
                    }
                }
                LazyVStack(spacing: 0) {
                    ForEach(Array(inspection.codePoints.enumerated()), id: \.offset) { idx, cp in
                        let info = codePointInfo(cp, suspicious: idx < inspection.suspicious.count ? inspection.suspicious[idx] : nil)
                        HStack(alignment: .top, spacing: 10) {
                            Text(info.glyph)
                                .font(.title2)
                                .frame(minWidth: 40)
                                .foregroundColor(scheme.inkColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(info.hex)  \(info.name)")
                                    .font(.caption.monospaced())
                                    .foregroundColor(info.suspicious ? scheme.errorColor : scheme.inkColor)
                                Text("\(info.category) \u{00B7} \(info.block)\nUTF-8 \(info.utf8) \u{00B7} UTF-16 \(info.utf16)\n\(info.escapes)")
                                    .font(.caption2)
                                    .foregroundColor(scheme.variantColor)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 8)
                        .background(info.suspicious ? scheme.errorColor.opacity(0.15) : scheme.slabColor)
                        Divider().background(scheme.outlineVariantColor)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else if tab == 1 {
                MonoTextEditor("Text", text: $input, minHeight: 100, identifier: "uni_norm_input")
                LabeledValueSlab(normRows, identifierPrefix: "uni_norm_row")
            } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        Text("Dec  Hex  Oct  Binary   Char")
                            .font(.caption.monospaced())
                            .foregroundColor(scheme.variantColor)
                            .padding(.vertical, 4)
                        ForEach(0..<128, id: \.self) { cp in
                            Text(asciiRow(cp))
                                .font(.caption.monospaced())
                                .foregroundColor(scheme.inkColor)
                        }
                    }
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
    }
}
