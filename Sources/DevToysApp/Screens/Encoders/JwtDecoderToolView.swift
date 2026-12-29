// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct JwtDecoderToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Decode, 1 Verify, 2 Sign
    @State private var token = ""
    @State private var decoded: DecodedJwt?
    @State private var error: String?
    @State private var tokenList: [String] = []

    // Verify state
    @State private var verifyKey = ""
    @State private var secretIsBase64 = false
    @State private var verdict: JwtVerdict?

    // Sign state
    @State private var signHeader = "{\"alg\":\"HS256\",\"typ\":\"JWT\"}"
    @State private var signPayload = "{\"sub\":\"1234567890\",\"name\":\"John Doe\",\"iat\":1516239022}"
    @State private var signAlg = "HS256"
    @State private var signKey = "your-256-bit-secret"
    @State private var signSecretB64 = false
    @State private var signedToken = ""
    @State private var signError: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recomputeDecode() {
        error = nil
        decoded = nil
        tokenList = extractTokens(token)
        let cleaned = tokenList.first ?? token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        do {
            decoded = try decodeJwt(cleaned)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func runVerify() {
        let target = tokenList.first ?? token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            verdict = JwtVerdict(valid: false, message: "Paste a JWT token to verify.")
            return
        }
        verdict = verifyJwt(target, keyText: verifyKey, secretIsBase64: secretIsBase64)
    }

    private func runSign() {
        signError = nil
        signedToken = ""
        do {
            signedToken = try signJwt(headerJson: signHeader, payloadJson: signPayload, alg: signAlg, keyText: signKey, secretIsBase64: signSecretB64)
        } catch {
            signError = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Decode" : ($0 == 1 ? "Verify" : "Sign") })

            if tab == 0 {
                MonoTextEditor("JWT or Authorization header", text: $token, minHeight: 110, identifier: "jwt_input")
                if tokenList.count > 1 {
                    SegmentedSelector(Array(0..<min(tokenList.count, 10)), selection: Binding(
                        get: { 0 },
                        set: { idx in token = tokenList[idx]; recomputeDecode() }
                    ), label: "Found \(tokenList.count) tokens") { "Token \($0 + 1)" }
                }
                if let err = error {
                    ErrorBannerView(err)
                } else if let d = decoded {
                    if let warn = jwtWarning(d) {
                        NoticeTextView(warn)
                    }
                    if let note = jwtNote(d) {
                        NoticeTextView(note)
                    }
                    OutputPanelView(jwtPrettyJson(d.header), label: "Header", showShare: false, identifier: "jwt_header")
                    if let payload = d.payload {
                        OutputPanelView(jwtPrettyJson(payload), label: "Payload", showShare: false, identifier: "jwt_payload")
                    } else {
                        NoticeTextView("Signature-only JWE token (unencrypted payload).")
                    }
                    LabeledValueSlab(jwtClaimRows(d), identifierPrefix: "jwt_claim")
                }
            } else if tab == 1 {
                MonoTextEditor("JWT", text: $token, minHeight: 90, identifier: "jwt_verify_token")
                MonoTextEditor("Key (PEM, JWK, or HMAC secret)", text: $verifyKey, minHeight: 90, identifier: "jwt_verify_key")
                ToggleChip("Secret is Base64", isOn: $secretIsBase64)
                Button("Verify signature") { runVerify() }
                    .buttonStyle(.borderedProminent)
                if let v = verdict {
                    NoticeTextView(v.valid ? "Signature valid" : "Signature invalid")
                    ErrorBannerView(v.message)
                }
            } else {
                SingleLineField("Algorithm", text: $signAlg, identifier: "jwt_sign_alg")
                OptionPickerField("Quick select", options: jwtSignAlgs, selection: $signAlg) { $0 }
                MonoTextEditor("Header JSON", text: $signHeader, minHeight: 80, identifier: "jwt_sign_header")
                MonoTextEditor("Payload JSON", text: $signPayload, minHeight: 100, identifier: "jwt_sign_payload")
                MonoTextEditor("Signing key or secret", text: $signKey, minHeight: 80, identifier: "jwt_sign_key")
                ToggleChip("Secret is Base64", isOn: $signSecretB64)
                Button("Sign JWT") { runSign() }
                    .buttonStyle(.borderedProminent)
                if let err = signError {
                    ErrorBannerView(err)
                } else if !signedToken.isEmpty {
                    OutputPanelView(signedToken, label: "Signed JWT", identifier: "jwt_signed_output")
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                token = t
                recomputeDecode()
            }
        }
        .onChange(of: token) { _ in recomputeDecode() }
    }
}
