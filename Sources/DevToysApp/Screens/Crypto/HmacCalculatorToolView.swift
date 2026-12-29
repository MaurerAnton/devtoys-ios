// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct HmacCalculatorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var algorithm = "HmacSHA256"
    @State private var message = "Hello, DevToys!"
    @State private var key = "secret-key"
    @State private var keyIsBase64 = false
    @State private var rows: [(String, String)] = []
    @State private var error: String?
    @State private var expectedSignature = ""
    @State private var matchNote = ""
    @State private var lastMac: [UInt8] = []

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        matchNote = ""
        let keyBytes: [UInt8]
        if keyIsBase64 {
            keyBytes = base64DecodeBytes(key)
        } else {
            keyBytes = Array(key.utf8)
        }
        do {
            let mac = try computeHmac(algo: algorithm, key: keyBytes, data: Array(message.utf8))
            lastMac = mac
            rows = hmacRows(mac)
            let trimmed = expectedSignature.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                matchNote = signatureMatches(expected: trimmed, mac: mac) ? "Matches signature" : "Does not match signature"
            }
        } catch {
            self.error = error.localizedDescription
            rows = []
            lastMac = []
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            OptionPickerField("Algorithm", options: hmacAlgorithms, selection: $algorithm) { $0 }
            SingleLineField("Key / Secret", text: $key, isSecure: true, showToggle: true, identifier: "hmac_key")
            ToggleChip("Key is Base64", isOn: $keyIsBase64)
            MonoTextEditor("Message", text: $message, minHeight: 100, identifier: "hmac_message")
            if let err = error {
                ErrorBannerView(err)
            } else if !rows.isEmpty {
                LabeledValueSlab(rows, identifierPrefix: "hmac_row")
                SingleLineField("Verify signature / webhook", text: $expectedSignature, placeholder: "sha256=... or hex/base64", identifier: "hmac_verify")
                if !matchNote.isEmpty {
                    NoticeTextView(matchNote)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { message = t }
            recompute()
        }
        .onChange(of: algorithm) { _ in recompute() }
        .onChange(of: key) { _ in recompute() }
        .onChange(of: keyIsBase64) { _ in recompute() }
        .onChange(of: message) { _ in recompute() }
        .onChange(of: expectedSignature) { _ in recompute() }
    }
}
