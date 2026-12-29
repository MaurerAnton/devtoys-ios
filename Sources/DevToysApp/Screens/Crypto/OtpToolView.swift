// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct OtpToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Generate, 1 Build URI
    @State private var uriInput = ""
    @State private var params: OtpParams?
    @State private var code = ""
    @State private var countdown = 30
    @State private var error: String?
    @State private var customCounter: Int64 = 1
    @State private var showSecret = false

    // Build URI state
    @State private var bIssuer = "Example"
    @State private var bAccount = "user@example.com"
    @State private var bSecret = ""
    @State private var bAlg = "SHA1"
    @State private var bDigits = 6
    @State private var bPeriod = 30
    @State private var bType = "totp"

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func refreshCode(now: Date = Date()) {
        error = nil
        guard let p = params else { code = ""; return }
        do {
            let key = try otpBase32Decode(p.secret)
            let epoch = Int64(now.timeIntervalSince1970)
            if p.type == "hotp" {
                code = hotp(key: key, counter: customCounter, algorithm: p.algorithm, digits: p.digits)
                countdown = 0
            } else {
                let ctr = totpCounter(epochSeconds: epoch, period: max(1, p.period))
                code = hotp(key: key, counter: ctr, algorithm: p.algorithm, digits: p.digits)
                let rem = Int64(p.period) - (epoch % Int64(max(1, p.period)))
                countdown = Int(rem)
            }
        } catch {
            self.error = error.localizedDescription
            code = ""
        }
    }

    private func parseUri() {
        error = nil
        params = nil
        code = ""
        let trimmed = uriInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let p = try parseOtpAuthUri(trimmed)
            params = p
            refreshCode()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func buildNewUri() {
        let secret = bSecret.isEmpty ? otpSecretOf(uriInput) : bSecret
        let p = OtpParams(
            type: bType,
            secret: secret,
            issuer: bIssuer,
            account: bAccount,
            algorithm: bAlg,
            digits: bDigits,
            period: bPeriod,
            counter: 1
        )
        uriInput = buildOtpAuthUri(p)
        parseUri()
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $tab, title: { $0 == 0 ? "Generate" : "Build URI" })
            if tab == 0 {
                MonoTextEditor("otpauth:// URI or Base32 secret", text: $uriInput, minHeight: 100, identifier: "otp_input")
                HStack(spacing: 8) {
                    Button("Use secret as input") {
                        let sec = otpSecretOf(uriInput)
                        if !sec.isEmpty {
                            bSecret = sec
                            buildNewUri()
                            tab = 0
                        }
                    }
                    .buttonStyle(.bordered)
                    Button("Random secret") {
                        bSecret = randomBase32Secret()
                        buildNewUri()
                        tab = 0
                    }
                    .buttonStyle(.bordered)
                }
                if let err = error {
                    ErrorBannerView(err)
                } else if let p = params {
                    SlabBox {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("\(p.type.uppercased()) \u{00B7} \(p.algorithm) \u{00B7} \(p.digits) digits")
                                    .font(.caption)
                                    .foregroundColor(scheme.variantColor)
                                Spacer()
                                if p.type != "hotp" {
                                    Text("\(countdown)s")
                                        .font(.caption.monospaced())
                                        .foregroundColor(scheme.accentColor)
                                }
                            }
                            Text(code)
                                .font(.system(size: 38, weight: .bold, design: .monospaced))
                                .foregroundColor(scheme.inkColor)
                                .textSelection(.enabled)
                                .accessibilityIdentifier("otp_code")
                            HStack {
                                Button {
                                    UIPasteboard.general.string = code
                                    appState.showToast("Copied code")
                                } label: {
                                    Label("Copy code", systemImage: "doc.on.doc")
                                }
                                .font(.footnote)
                                Spacer()
                                if !p.account.isEmpty || !p.issuer.isEmpty {
                                    Text([p.issuer, p.account].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                }
                            }
                        }
                    }
                    if p.type == "hotp" {
                        HStack {
                            Stepper("Counter: \(customCounter)", value: $customCounter, in: 0...10_000_000)
                                .foregroundColor(scheme.inkColor)
                        }
                    }
                    LabeledValueSlab([
                        ("Type", p.type.uppercased()),
                        ("Label", [p.issuer, p.account].filter { !$0.isEmpty }.joined(separator: ":")),
                        ("Algorithm", p.algorithm),
                        ("Digits", "\(p.digits)"),
                        ("Period", p.type == "hotp" ? "Counter \(customCounter)" : "\(p.period) s"),
                        ("Secret", showSecret ? p.secret : String(repeating: "\u{2022}", count: min(p.secret.count, 24)))
                    ], identifierPrefix: "otp_row")
                    Button(showSecret ? "Hide secret" : "Reveal secret") {
                        showSecret.toggle()
                    }
                    .font(.footnote)
                }
            } else {
                SingleLineField("Type (totp or hotp)", text: $bType, identifier: "otp_build_type")
                SingleLineField("Issuer", text: $bIssuer, identifier: "otp_build_issuer")
                SingleLineField("Account", text: $bAccount, identifier: "otp_build_account")
                SingleLineField("Base32 secret (leave blank to reuse current)", text: $bSecret, identifier: "otp_build_secret")
                OptionPickerField("Algorithm", options: otpAlgorithms, selection: $bAlg) { $0 }
                Stepper("Digits: \(bDigits)", value: $bDigits, in: 6...8, step: 2)
                    .foregroundColor(scheme.inkColor)
                Stepper("Period: \(bPeriod) s", value: $bPeriod, in: 15...120, step: 15)
                    .foregroundColor(scheme.inkColor)
                Button("Create otpauth:// URI") { buildNewUri() }
                    .buttonStyle(.borderedProminent)
                if !uriInput.isEmpty {
                    OutputPanelView(maskOtpSecret(uriInput), label: "otpauth URI", identifier: "otp_built_uri")
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                uriInput = t
                parseUri()
            }
        }
        .onChange(of: uriInput) { _ in parseUri() }
        .onChange(of: customCounter) { _ in refreshCode() }
        .onReceive(timer) { now in
            if tab == 0 && params != nil { refreshCode(now: now) }
        }
    }
}
