// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct X509DecoderToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = ""
    @State private var certs: [DecodedCertificate] = []
    @State private var unreadable = 0
    @State private var error: String?
    @State private var showFilePicker = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        certs = []
        unreadable = 0
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let parsed = try parseCertificates(trimmed)
            certs = parsed.certificates
            unreadable = parsed.unreadable
            if certs.isEmpty {
                error = "No certificate found. Paste PEM or Base64-encoded DER."
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            HStack {
                Button {
                    showFilePicker = true
                } label: {
                    Label("Open certificate file", systemImage: "folder")
                }
                .buttonStyle(.bordered)
            }
            MonoTextEditor("Certificate (PEM or Base64 DER)", text: $input, minHeight: 130, identifier: "x509_input")
            if let err = error {
                ErrorBannerView(err)
            }
            if unreadable > 0 {
                NoticeTextView("\(unreadable) block(s) could not be parsed as X.509 certificates.")
            }
            ForEach(Array(certs.enumerated()), id: \.offset) { idx, cert in
                VStack(alignment: .leading, spacing: 8) {
                    if certs.count > 1 {
                        Text("Certificate \(idx + 1)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(scheme.inkColor)
                    }
                    LabeledValueSlab(cert.fields, identifierPrefix: "x509_row_\(idx)")
                    OutputPanelView(cert.text, label: "All fields", showShare: false, identifier: "x509_text_\(idx)")
                }
            }
        }
        .sheet(isPresented: $showFilePicker) {
            DocumentFilePicker(contentTypes: [.data, .text]) { url in
                if let data = try? Data(contentsOf: url) {
                    let bytes = Array(data)
                    if let text = utf8OrNull(bytes) {
                        input = text
                    } else {
                        input = encodePem("CERTIFICATE", der: bytes)
                    }
                    recompute()
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                input = t
                recompute()
            }
        }
        .onChange(of: input) { _ in recompute() }
    }
}

private func encodePem(_ label: String, der: [UInt8]) -> String {
    toPem(label: label, der: der)
}
