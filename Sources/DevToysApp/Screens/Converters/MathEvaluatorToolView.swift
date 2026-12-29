// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct MathEvaluatorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var expr = "(0xFF + 1) * 2 ^ 3"
    @State private var rows: [(String, String)] = []
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        rows = []
        let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let res = try evaluateExpression(trimmed)
            rows = mathResultRows(res)
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Expression", text: $expr, minHeight: 110, isError: error != nil, identifier: "math_input")
            NoticeTextView("Operators: + - * / % ^ (power), & | xor ~ << >>. Functions: sqrt, ln, log, log2, sin, cos, tan, abs, round, min, max.")
            if let err = error {
                ErrorBannerView(err)
            } else if !rows.isEmpty {
                LabeledValueSlab(rows, identifierPrefix: "math_row")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { expr = t }
            recompute()
        }
        .onChange(of: expr) { _ in recompute() }
    }
}
