// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct ColorPickerToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "#2F7DE1"
    @State private var argb: UInt32 = 0xFF2F7DE1
    @State private var error: String?
    @State private var formats: [(String, String)] = []
    @State private var monoSwatches: [UInt32] = []
    @State private var selectedVision: ColorVision? = nil

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        guard let parsed = parseColor(input) else {
            error = "Could not parse \"\(input)\". Try #2F7DE1, rgb(47,125,225), hsl(215, 75%, 53%), or a CSS color name."
            formats = []
            monoSwatches = []
            return
        }
        argb = parsed
        formats = colorFormats(parsed)
        if let ok = toOklch(parsed) as [Double]? {
            _ = ok
        }
        // Build monochromatic swatches via OKLCH
        let l = toOklch(parsed)[0]
        let c = toOklch(parsed)[1]
        let h = toOklch(parsed)[2]
        let steps = [-0.28, -0.18, -0.08, 0.0, 0.10, 0.20, 0.30]
        monoSwatches = steps.map { d in
            oklchToArgb(max(0.0, min(1.0, l + d)), c * (1.0 - abs(d) * 0.6), h, alphaInt: alphaOf(parsed))
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(argb: argb))
                .frame(height: 76)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(scheme.outlineColor, lineWidth: 1)
                )
                .accessibilityIdentifier("color_preview_box")

            SingleLineField("Color value", text: $input, placeholder: "#2F7DE1, rgb(...), hsl(...), color name", isError: error != nil, identifier: "color_input")

            if let err = error {
                ErrorBannerView(err)
            } else {
                if !monoSwatches.isEmpty {
                    Text("Monochromatic shades")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(scheme.variantColor)
                    HStack(spacing: 6) {
                        ForEach(Array(monoSwatches.enumerated()), id: \.offset) { _, swatch in
                            Button {
                                input = formatHex(swatch)
                                recompute()
                            } label: {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color(argb: swatch))
                                    .frame(height: 36)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(scheme.outlineColor, lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let vision = selectedVision {
                    let sim = vision.simulate(argb)
                    SlabBox {
                        HStack {
                            RoundedRectangle(cornerRadius: 6).fill(Color(argb: sim)).frame(width: 44, height: 32)
                            VStack(alignment: .leading) {
                                Text("Simulated: \(vision.label)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(scheme.inkColor)
                                Text(formatHex(sim))
                                    .font(.caption.monospaced())
                                    .foregroundColor(scheme.variantColor)
                            }
                        }
                    }
                }

                OptionPickerField("Color vision simulation", options: [nil] as [ColorVision?] + ColorVision.allCases.map { Optional($0) }, selection: $selectedVision) { opt in
                    opt?.label ?? "None"
                }

                LabeledValueSlab(formats, identifierPrefix: "color_fmt_row")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
    }
}

private extension Color {
    init(argb: UInt32) {
        self.init(
            .sRGB,
            red: Double(redOf(argb)) / 255.0,
            green: Double(greenOf(argb)) / 255.0,
            blue: Double(blueOf(argb)) / 255.0,
            opacity: Double(alphaOf(argb)) / 255.0
        )
    }
}
