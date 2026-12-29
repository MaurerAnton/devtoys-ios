// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct StringEscapeToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "Say \"hi\"\n\tto caf\u{00E9}"
    @State private var format: EscapeFormat = .json
    @State private var unescapeMode = false
    @State private var output = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        do {
            output = unescapeMode ? try unescapeString(input, format: format) : escapeString(input, format: format)
        } catch {
            self.error = error.localizedDescription
            output = ""
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Input", text: $input, minHeight: 120, identifier: "esc_input")
            OptionPickerField("Format", options: EscapeFormat.allCases, selection: $format) { $0.label }
            SegmentedSelector([false, true], selection: $unescapeMode) { $0 ? "Unescape" : "Escape" }
            if let err = error {
                ErrorBannerView(err)
            } else {
                OutputPanelView(output, label: unescapeMode ? "Unescaped" : "Escaped", identifier: "esc_output")
                if !output.isEmpty {
                    Button {
                        input = output
                        unescapeMode.toggle()
                        recompute()
                    } label: {
                        Label("Use result as input", systemImage: "arrow.up.arrow.down")
                    }
                    .font(.footnote)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: format) { _ in recompute() }
        .onChange(of: unescapeMode) { _ in recompute() }
    }
}
