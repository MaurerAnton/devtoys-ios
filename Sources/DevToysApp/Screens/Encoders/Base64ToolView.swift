// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct Base64ToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode = 0 // 0 Encode, 1 Decode
    @State private var input = "Hello, DevToys!"
    @State private var urlSafe = false
    @State private var padding = true
    @State private var wrap = false
    @State private var output = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        if mode == 0 {
            output = base64Encode(input, urlSafe: urlSafe, padding: padding, wrap: wrap)
        } else {
            do {
                _ = try base64DecodeChecked(input)
                let bytes = base64DecodeBytes(input)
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
            MonoTextEditor("Input", text: $input, minHeight: 130, identifier: "b64_input")
            HStack(spacing: 12) {
                ToggleChip("URL-safe", isOn: $urlSafe)
                ToggleChip("Padding", isOn: $padding)
                ToggleChip("Wrap at 76", isOn: $wrap)
            }
            HStack {
                Button {
                    input = UIPasteboard.general.string ?? ""
                    recompute()
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                }
                Spacer()
                Button {
                    input = ""
                    recompute()
                } label: {
                    Label("Clear", systemImage: "xmark")
                }
                .disabled(input.isEmpty)
            }
            .font(.footnote)

            if let error = error {
                ErrorBannerView(error)
            } else {
                OutputPanelView(output, label: mode == 0 ? "Base64" : "Decoded", identifier: "b64_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                input = t
            }
            recompute()
        }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: urlSafe) { _ in recompute() }
        .onChange(of: padding) { _ in recompute() }
        .onChange(of: wrap) { _ in recompute() }
    }
}

private func base64DecodeChecked(_ input: String) throws -> String {
    let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return "" }
    if trimmed.range(of: "^[A-Za-z0-9+/=\\s_-]+$", options: .regularExpression) == nil {
        throw ToolError("This is not valid Base64.")
    }
    return base64Decode(input)
}
