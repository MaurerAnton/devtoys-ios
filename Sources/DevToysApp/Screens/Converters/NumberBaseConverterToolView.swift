// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct NumberBaseConverterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "255"
    @State private var inputRadix = 10
    @State private var bitWidth = 32
    @State private var signed = false
    @State private var group = true
    @State private var littleEndian = false
    @State private var rows: [(String, String)] = []
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private let radices: [(Int, String)] = [
        (10, "Decimal"), (16, "Hex"), (2, "Binary"), (8, "Octal"), (36, "Base 36")
    ]
    private let widths = [8, 16, 32, 64]

    private func recompute() {
        error = nil
        rows = []
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let raw = parseBig(trimmed, radix: inputRadix) else {
            error = "Not a valid base-\(inputRadix) integer."
            return
        }
        if signed {
            guard let pattern = toWidth(raw, bits: bitWidth) else {
                error = "Value is out of range for a signed \(bitWidth)-bit integer."
                return
            }
            let minSigned = -(BigInt.one << (bitWidth - 1))
            let maxSigned = (BigInt.one << (bitWidth - 1)) - BigInt.one
            var out: [(String, String)] = [
                ("Unsigned (bit pattern)", formatRadix(pattern, radix: 10)),
                ("Signed (\(bitWidth)-bit)", formatRadix(signedOf(pattern, bits: bitWidth), radix: 10))
            ]
            for (r, name) in radices {
                out.append((name, formatRadix(pattern, radix: r, group: group, prefix: r == 16 || r == 2 || r == 8, padTo: r == 16 ? bitWidth / 4 : (r == 2 ? bitWidth : 0))))
            }
            out.append(("Big-endian bytes", byteOrder(pattern, bits: bitWidth, littleEndian: false)))
            out.append(("Little-endian bytes", byteOrder(pattern, bits: bitWidth, littleEndian: true)))
            _ = minSigned; _ = maxSigned
            rows = out
        } else {
            var out: [(String, String)] = []
            for (r, name) in radices {
                out.append((name, formatRadix(raw, radix: r, group: group, prefix: r == 16 || r == 2 || r == 8)))
            }
            if let pattern = toWidth(raw, bits: bitWidth) {
                out.append(("\(bitWidth)-bit signed", formatRadix(signedOf(pattern, bits: bitWidth), radix: 10)))
                out.append(("Big-endian bytes", byteOrder(pattern, bits: bitWidth, littleEndian: false)))
                out.append(("Little-endian bytes", byteOrder(pattern, bits: bitWidth, littleEndian: true)))
            }
            rows = out
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SingleLineField("Value", text: $input, identifier: "base_input")
            SegmentedSelector(radices.map { $0.0 }, selection: $inputRadix, label: "Input base") { r in
                radices.first { $0.0 == r }?.1 ?? "\(r)"
            }
            HStack(spacing: 10) {
                SegmentedSelector(widths, selection: $bitWidth, label: "Bit width") { "\($0)-bit" }
            }
            HStack(spacing: 10) {
                ToggleChip("Treat input as signed", isOn: $signed)
                ToggleChip("Group digits", isOn: $group)
            }
            if let err = error {
                ErrorBannerView(err)
            } else if !rows.isEmpty {
                LabeledValueSlab(rows, identifierPrefix: "base_row")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: inputRadix) { _ in recompute() }
        .onChange(of: bitWidth) { _ in recompute() }
        .onChange(of: signed) { _ in recompute() }
        .onChange(of: group) { _ in recompute() }
    }
}
