// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct KeyPairGeneratorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var keyType: KeyType = .ecP256
    @State private var generated: GeneratedKeyPair?
    @State private var error: String?
    @State private var busy = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func generate() {
        busy = true
        error = nil
        generated = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<GeneratedKeyPair, Error>
            do {
                result = .success(try generateKeyPair(type: keyType))
            } catch {
                result = .failure(error)
            }
            DispatchQueue.main.async {
                busy = false
                switch result {
                case .success(let kp): generated = kp
                case .failure(let err): error = err.localizedDescription
                }
            }
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector(KeyType.allCases, selection: $keyType, label: "Key type") { $0.label }
            Button {
                generate()
            } label: {
                Label("Generate key pair", systemImage: "key.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy)
            .accessibilityIdentifier("kp_generate")

            if busy {
                ProgressView("Generating key pair…")
            }
            if let err = error {
                ErrorBannerView(err)
            }
            if let kp = generated {
                OutputPanelView(kp.publicPem, label: "Public key (SPKI PEM)", fileName: "public.pem", identifier: "kp_public_pem")
                OutputPanelView(kp.privatePem, label: "Private key (PKCS#8 PEM)", sensitive: true, fileName: "private.pem", identifier: "kp_private_pem")
                OutputPanelView(kp.publicJwk, label: "Public JWK", showShare: false, identifier: "kp_public_jwk")
                OutputPanelView(kp.privateJwk, label: "Private JWK", sensitive: true, showShare: false, identifier: "kp_private_jwk")
                OutputPanelView(kp.sshPublicKey, label: "OpenSSH public key", showShare: false, identifier: "kp_ssh")
                LabeledValueSlab([("SSH SHA-256 fingerprint", kp.sshFingerprint)], identifierPrefix: "kp_fp")
            }
        }
        .onAppear {
            if generated == nil && !busy { generate() }
        }
    }
}
