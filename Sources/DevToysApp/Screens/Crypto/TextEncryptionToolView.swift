// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct TextEncryptionToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode = 0 // 0 Encrypt, 1 Decrypt
    @State private var input = "Secret message"
    @State private var secret = "passphrase"
    @State private var usePassword = true
    @State private var gcm = true
    @State private var iterations = defaultPbkdf2Iterations
    @State private var output = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        let trimmed = input
        guard !trimmed.isEmpty else { output = ""; return }
        do {
            if mode == 0 {
                output = try encryptText(plain: trimmed, gcm: gcm, usePassword: usePassword, secret: secret, iterations: iterations)
            } else {
                let bytes = try decryptBytes(blob: trimmed, gcm: gcm, usePassword: usePassword, secret: secret, iterations: iterations)
                let ct = decryptedText(bytes)
                if ct.isUtf8 {
                    output = ct.text
                } else {
                    output = hexString(bytes, upper: false)
                }
            }
        } catch {
            self.error = error.localizedDescription
            output = ""
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $mode, title: { $0 == 0 ? "Encrypt" : "Decrypt" })
            SegmentedSelector([true, false], selection: $gcm, label: "Mode") { $0 ? "AES-GCM" : "AES-CBC" }
            SegmentedSelector([true, false], selection: $usePassword, label: "Key source") { $0 ? "Password (PBKDF2)" : "Raw key (hex/Base64)" }
            MonoTextEditor(mode == 0 ? "Plaintext" : "Encrypted Base64", text: $input, minHeight: 110, identifier: "enc_input")
            SingleLineField(usePassword ? "Password" : "AES key (16/24/32 bytes)", text: $secret, isSecure: true, showToggle: true, identifier: "enc_secret")
            if usePassword {
                Stepper("PBKDF2 iterations: \(iterations)", value: $iterations, in: 1000...1_000_000, step: 100_000)
                    .foregroundColor(scheme.inkColor)
            }
            Button {
                recompute()
            } label: {
                Label(mode == 0 ? "Encrypt" : "Decrypt", systemImage: mode == 0 ? "lock.fill" : "lock.open.fill")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("enc_run")

            if let err = error {
                ErrorBannerView(err)
            } else if !output.isEmpty {
                OutputPanelView(output, label: mode == 0 ? "Encrypted (Base64)" : "Decrypted", sensitive: true, identifier: "enc_output")
            }
            NoticeTextView("Authenticated AES-GCM (nonce + ciphertext + tag) or OpenSSL-compatible salted AES-CBC with PKCS#7 padding.")
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
        }
    }
}
