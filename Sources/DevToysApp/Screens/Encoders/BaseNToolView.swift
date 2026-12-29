// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct BaseNToolView: View {
    @EnvironmentObject private var appState: AppState
    let descriptor: ToolDescriptor

    @State private var encoding: BaseN = .base32
    @State private var input = "Hello, DevToys!"
    @State private var output = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        do {
            output = try encoding.encode(Array(input.utf8))
        } catch {
            self.error = error.localizedDescription
            output = ""
        }
    }

    private func decodeAndReplace() {
        error = nil
        do {
            let bytes = try encoding.decode(input)
            if let text = utf8OrNull(bytes), isMeaningful(bytes) {
                input = text
            } else {
                input = hexDump(bytes)
            }
            recompute()
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            OptionPickerField("Encoding", options: BaseN.allCases, selection: $encoding) { $0.label }
            MonoTextEditor("Input", text: $input, minHeight: 120, identifier: "basen_input")
            HStack {
                Button("Encode") { recompute() }
                    .buttonStyle(.borderedProminent)
                Button("Decode as input") { decodeAndReplace() }
                    .buttonStyle(.bordered)
            }
            if let error = error {
                ErrorBannerView(error)
            } else {
                OutputPanelView(output, label: encoding.label, identifier: "basen_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: encoding) { _ in recompute() }
        .onChange(of: input) { _ in recompute() }
    }
}
