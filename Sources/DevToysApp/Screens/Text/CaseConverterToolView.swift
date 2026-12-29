// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct CaseConverterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "The quick brown fox"
    @State private var useDeviceLocale = false
    @State private var detected: String?
    @State private var rows: [(String, String)] = []

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        let loc = useDeviceLocale ? Locale.current : Locale(identifier: "en_US_POSIX")
        detected = detectCase(input)
        rows = caseConversions(locale: loc).map { ($0.0, $0.1(input)) }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Text", text: $input, minHeight: 110, identifier: "case_input")
            if let det = detected {
                NoticeTextView("Detected: \(det)")
            }
            ToggleChip("Use device locale for prose cases", isOn: $useDeviceLocale)
            SlabBox {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                        Button {
                            UIPasteboard.general.string = row.1
                            appState.showToast("Copied \(row.0)")
                        } label: {
                            HStack(alignment: .center) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.0)
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(scheme.variantColor)
                                    Text(row.1.isEmpty ? "\u{2013}" : previewOf(row.1, max: 1000))
                                        .font(devToysCodeFont)
                                        .foregroundColor(scheme.inkColor)
                                        .lineLimit(3)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                                if !row.1.isEmpty {
                                    Image(systemName: "doc.on.doc")
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                }
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("case_row_\(row.0)")
                        if idx < rows.count - 1 {
                            Divider().background(scheme.outlineVariantColor)
                        }
                    }
                }
            }
            NoticeTextView("Tap a row to copy it.")
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: useDeviceLocale) { _ in recompute() }
    }
}
