// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct MacAddressToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "00:1A:2B:3C:4D:5E"
    @State private var vendors: [String: String] = [:]
    @State private var macs: [String] = []
    @State private var fromIpv6 = false
    @State private var error: String?
    @State private var csvOut = ""
    @State private var showPicker = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        let res = macsFromInput(input)
        macs = res.macs
        fromIpv6 = res.fromIpv6
        csvOut = macListCsv(macs, vendors: vendors)
        if !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && macs.isEmpty {
            error = "No valid MAC address or EUI-64 IPv6 interface ID found. Example: 00:1A:2B:3C:4D:5E or 021A:2BFF:FE3C:4D5E."
        }
    }

    private func importOui(_ url: URL) {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return }
        let map = parseOui(content.components(separatedBy: .newlines))
        if isOuiListing(map) {
            vendors = map
            appState.showToast("Loaded \(map.count) OUI prefixes")
        } else {
            appState.showToast("File does not look like an OUI vendor list")
        }
        recompute()
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("MAC addresses or EUI-64 IPv6", text: $input, minHeight: 100, identifier: "mac_input")
            HStack(spacing: 8) {
                Button {
                    showPicker = true
                } label: {
                    Label("Import OUI vendor list", systemImage: "folder")
                }
                .font(.footnote)
                if !vendors.isEmpty {
                    Text("\(vendors.count) prefixes")
                        .font(.caption)
                        .foregroundColor(scheme.variantColor)
                    Button("Clear") {
                        vendors = [:]
                        recompute()
                    }
                    .font(.caption)
                }
            }
            if let err = error {
                ErrorBannerView(err)
            } else if !macs.isEmpty {
                ForEach(Array(macs.enumerated()), id: \.offset) { idx, mac in
                    let vendor = vendorName(mac, vendors: vendors.isEmpty ? nil : vendors)
                    LabeledValueSlab(macRows(mac, vendor: vendor, fromIpv6: fromIpv6), identifierPrefix: "mac_row_\(idx)")
                }
                OutputPanelView(csvOut, label: "CSV export", identifier: "mac_csv")
            }
        }
        .sheet(isPresented: $showPicker) {
            DocumentFilePicker(contentTypes: [.plainText, .text, .commaSeparatedText]) { url in
                importOui(url)
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
    }
}
