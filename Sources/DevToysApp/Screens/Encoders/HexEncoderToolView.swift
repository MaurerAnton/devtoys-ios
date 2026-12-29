// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct HexEncoderToolView: View {
    @EnvironmentObject private var appState: AppState
    let descriptor: ToolDescriptor

    @State private var input = "Hello, DevToys!"
    @State private var format: HexFormat = .plain
    @State private var uppercase = false
    @State private var output = ""
    @State private var mode = 0 // 0 encode, 1 decode
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        if mode == 0 {
            output = hexEncode(input, format: format, upper: uppercase)
        } else {
            do {
                let bytes = try hexDecodeBytes(input)
                if let text = utf8OrNull(bytes), isMeaningful(bytes) {
                    output = text
                } else {
                    output = hexDump(bytes)
                }
            } catch {
                self.error = error.localizedDescription
                output = ""
            }
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $mode, title: { $0 == 0 ? "Encode" : "Decode" })
            MonoTextEditor("Input", text: $input, minHeight: 120, identifier: "hex_input")
            if mode == 0 {
                OptionPickerField("Format", options: HexFormat.allCases, selection: $format) { $0.label }
                ToggleChip("Uppercase", isOn: $uppercase)
            }
            if let error = error {
                ErrorBannerView(error)
            } else {
                OutputPanelView(output, label: mode == 0 ? "Hex" : "Decoded", identifier: "hex_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: format) { _ in recompute() }
        .onChange(of: uppercase) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
    }
}
