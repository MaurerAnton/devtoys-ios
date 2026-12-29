// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct IpConverterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "192.168.1.1"
    @State private var rows: [(String, String)] = []
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        rows = []
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let addr = parseIpFlexible(trimmed) {
            let val = addr.value
            let bits = addr.bits
            let hex = val.toString(radix: 16, uppercase: true)
            let paddedHex = String(repeating: "0", count: max(0, bits / 4 - hex.count)) + hex
            let binary = val.toString(radix: 2)
            let paddedBin = String(repeating: "0", count: max(0, bits - binary.count)) + binary
            let decimal = val.toString(radix: 10)
            var out: [(String, String)] = [
                ("IPv4", formatIpv4(val.toInt())),
                ("IPv6 compressed", formatIp(addr)),
                ("IPv6 expanded", expandIpv6(val)),
                ("Integer (decimal)", decimal),
                ("Hex (0x...)", "0x" + paddedHex),
                ("Hex (pairs)", stride(from: 0, to: paddedHex.count, by: 2).map { i in
                    let s = paddedHex.index(paddedHex.startIndex, offsetBy: i)
                    let e = paddedHex.index(s, offsetBy: 2, clampedTo: paddedHex.endIndex)
                    return String(paddedHex[s..<e])
                }.joined(separator: ":")),
                ("Binary", paddedBin),
                ("Classification", classifyIp(addr)),
                ("PTR record", ptrName(addr))
            ]
            if !addr.v6 {
                let v4 = val.toInt()
                out.insert(("IPv4 class", ipv4Class(v4)), at: 7)
                out.append(("IPv4-mapped IPv6", "::ffff:" + formatIpv4(v4)))
            }
            for sep in [":", "-", "."] {
                let hexClean = paddedHex.lowercased()
                let pairs = stride(from: 0, to: hexClean.count, by: 2).map { i -> String in
                    let a = hexClean.index(hexClean.startIndex, offsetBy: i)
                    let b = hexClean.index(a, offsetBy: 2, clampedTo: hexClean.endIndex)
                    return String(hexClean[a..<b])
                }
                let formatted = pairs.joined(separator: sep)
                out.append(("MAC format (\(sep))", formatted))
            }
            rows = out
        } else {
            error = "Could not parse \"\(trimmed)\" as an IPv4 or IPv6 address or integer."
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SingleLineField("IP address or integer", text: $input, placeholder: "192.168.1.1, 2001:db8::1, or 3232235777", isError: error != nil, identifier: "ipconv_input")
            if let err = error {
                ErrorBannerView(err)
            } else if !rows.isEmpty {
                LabeledValueSlab(rows, identifierPrefix: "ipconv_row")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
    }
}
