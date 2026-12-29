// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct ContrastCheckerToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var fgText = "#1A1D21"
    @State private var bgText = "#F4F5F7"
    @State private var fg: UInt32 = 0xFF1A1D21
    @State private var bg: UInt32 = 0xFFF4F5F7
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        let parsedFg = parseColor(fgText)
        let parsedBg = parseColor(bgText)
        if let f = parsedFg { fg = compositSolid(f, over: 0xFFFFFFFF) }
        if let b = parsedBg { bg = compositSolid(b, over: 0xFFFFFFFF) }
        if parsedFg == nil { error = "Foreground color is not valid." }
        else if parsedBg == nil { error = "Background color is not valid." }
    }

    private func compositSolid(_ c: UInt32, over bgColor: UInt32) -> UInt32 {
        compositeOver(c, bgColor)
    }

    private func passBadge(_ pass: Bool, label: String, ratio: Double) -> some View {
        HStack(spacing: 4) {
            Image(systemName: pass ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(pass ? .green : .red)
            Text("\(label): \(pass ? "Pass" : "Fail") (\(ratioText(ratio)))")
                .font(.caption.weight(.medium))
                .foregroundColor(scheme.inkColor)
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            // Preview card
            VStack(alignment: .leading, spacing: 6) {
                Text("Large text sample 24pt")
                    .font(.title2.weight(.bold))
                    .foregroundColor(Color(.sRGB, red: Double(redOf(fg))/255, green: Double(greenOf(fg))/255, blue: Double(blueOf(fg))/255, opacity: 1))
                Text("Normal body text preview to check readability against the background.")
                    .font(.body)
                    .foregroundColor(Color(.sRGB, red: Double(redOf(fg))/255, green: Double(greenOf(fg))/255, blue: Double(blueOf(fg))/255, opacity: 1))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.sRGB, red: Double(redOf(bg))/255, green: Double(greenOf(bg))/255, blue: Double(blueOf(bg))/255, opacity: 1))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(scheme.outlineColor, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            SingleLineField("Foreground text color", text: $fgText, identifier: "contrast_fg")
            SingleLineField("Background color", text: $bgText, identifier: "contrast_bg")

            if let err = error {
                ErrorBannerView(err)
            } else {
                let ratio = contrastRatio(fg, bg)
                SlabBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(ratioText(ratio))
                            .font(.title2.weight(.bold))
                            .foregroundColor(scheme.inkColor)
                            .accessibilityIdentifier("contrast_ratio_value")
                        passBadge(ratio >= 4.5, label: "AA Normal text", ratio: ratio)
                        passBadge(ratio >= 3.0, label: "AA Large text", ratio: ratio)
                        passBadge(ratio >= 7.0, label: "AAA Normal text", ratio: ratio)
                        passBadge(ratio >= 4.5, label: "AAA Large text", ratio: ratio)
                        passBadge(ratio >= 3.0, label: "UI components", ratio: ratio)
                    }
                }
                HStack(spacing: 8) {
                    Button("Swap colors") {
                        let t = fgText
                        fgText = bgText
                        bgText = t
                        recompute()
                    }
                    .buttonStyle(.bordered)
                    if let readable = suggestReadable(fg, bg, target: 4.5) {
                        Button("Suggest readable (\(formatHex(readable)))") {
                            fgText = formatHex(readable)
                            recompute()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .font(.footnote)
                if let softened = Optional(softenForeground(fg, bg, maxRatio: comfortMaxContrast)), softened != fg {
                    Button("Soften to comfortable contrast (\(formatHex(softened)))") {
                        fgText = formatHex(softened)
                        recompute()
                    }
                    .font(.footnote)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { fgText = t }
            recompute()
        }
        .onChange(of: fgText) { _ in recompute() }
        .onChange(of: bgText) { _ in recompute() }
    }
}
