// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct ColorPaletteToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "#2F7DE1"
    @State private var baseColor: UInt32 = 0xFF2F7DE1
    @State private var paletteName = "primary"
    @State private var format: ScaleFormat = .css
    @State private var scale: [(Int, UInt32)] = []
    @State private var exported = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        guard let parsed = parseColor(input) else {
            error = "Could not parse \"\(input)\"."
            scale = []
            exported = ""
            return
        }
        baseColor = parsed
        scale = tintScale(parsed)
        exported = exportScale(scale, format: format, name: paletteName.isEmpty ? "primary" : paletteName)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SingleLineField("Base color", text: $input, placeholder: "#2F7DE1", isError: error != nil, identifier: "palette_input")
            if let err = error {
                ErrorBannerView(err)
            } else {
                // Swatch grid
                LazyVStack(spacing: 4) {
                    ForEach(Array(scale.enumerated()), id: \.offset) { _, item in
                        let step = item.0
                        let color = item.1
                        let ink: UInt32 = relativeLuminance(color) > 0.45 ? 0xFF101215 : 0xFFFFFFFF
                        Button {
                            UIPasteboard.general.string = formatHex(color)
                            appState.showToast("Copied #\(step) \(formatHex(color))")
                        } label: {
                            HStack {
                                Text("\(step)")
                                    .font(.caption.monospaced().weight(.semibold))
                                    .frame(width: 44, alignment: .leading)
                                Text(formatHex(color))
                                    .font(devToysCodeFont)
                                Spacer()
                                Image(systemName: "doc.on.doc")
                                    .font(.caption)
                            }
                            .foregroundColor(Color(.sRGB, red: Double(redOf(ink))/255, green: Double(greenOf(ink))/255, blue: Double(blueOf(ink))/255, opacity: 1))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(.sRGB, red: Double(redOf(color))/255, green: Double(greenOf(color))/255, blue: Double(blueOf(color))/255, opacity: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }

                SingleLineField("Palette name", text: $paletteName, placeholder: "primary", identifier: "palette_name")
                OptionPickerField("Export format", options: ScaleFormat.allCases, selection: $format) { $0.label }
                OutputPanelView(exported, label: format.label, identifier: "palette_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: paletteName) { _ in recompute() }
        .onChange(of: format) { _ in recompute() }
    }
}
