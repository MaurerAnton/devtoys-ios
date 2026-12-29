// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct OutputPanelView: View {
    @Environment(\.devtoysScheme) private var scheme
    @EnvironmentObject private var appState: AppState
    let text: String
    let label: String
    var sensitive: Bool = false
    var fileName: String? = nil
    var showShare: Bool = true
    var identifier: String? = nil
    @State private var masked = true

    public init(_ text: String, label: String = "Result", sensitive: Bool = false, fileName: String? = nil, showShare: Bool = true, identifier: String? = nil) {
        self.text = text
        self.label = label
        self.sensitive = sensitive
        self.fileName = fileName
        self.showShare = showShare
        self.identifier = identifier
    }

    private var displayed: String {
        if sensitive && masked && !text.isEmpty {
            return String(repeating: "\u{2022}", count: min(text.count, 48))
        }
        return previewOf(text)
    }

    public var body: some View {
        SlabBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(scheme.variantColor)
                    Spacer()
                    if sensitive && !text.isEmpty {
                        Button {
                            masked.toggle()
                        } label: {
                            Image(systemName: masked ? "eye" : "eye.slash")
                                .foregroundColor(scheme.variantColor)
                        }
                        .accessibilityIdentifier("reveal_sensitive")
                    }
                    CopyButton(text: text, accessibilityId: identifier.map { "\($0)_copy" } ?? "output_copy") {
                        appState.showToast("Copied to clipboard")
                    }
                    if showShare && !text.isEmpty {
                        ShareButton(text: text, fileName: fileName)
                    }
                }
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(displayed.isEmpty ? "\u{2013}" : displayed)
                        .font(devToysCodeFont)
                        .foregroundColor(scheme.inkColor)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityIdentifier(identifier ?? "output_panel_text")
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if displayed.count < text.count {
                    LongTextNote(shown: displayed.count, total: text.count)
                }
            }
        }
    }
}

public struct LongTextNote: View {
    @Environment(\.devtoysScheme) private var scheme
    let shown: Int
    let total: Int

    public init(shown: Int, total: Int) {
        self.shown = shown
        self.total = total
    }

    public var body: some View {
        Text("Showing first \(shown) of \(total) characters. Copy and Share use the full text.")
            .font(.caption2)
            .foregroundColor(scheme.variantColor)
    }
}

public struct LabeledValueSlab: View {
    @Environment(\.devtoysScheme) private var scheme
    @EnvironmentObject private var appState: AppState
    let rows: [(String, String)]
    var sensitive: Bool = false
    var identifierPrefix: String = "value_row"
    @State private var revealed = false

    public init(_ rows: [(String, String)], sensitive: Bool = false, identifierPrefix: String = "value_row") {
        self.rows = rows
        self.sensitive = sensitive
        self.identifierPrefix = identifierPrefix
    }

    public var body: some View {
        SlabBox {
            VStack(alignment: .leading, spacing: 0) {
                if sensitive && !rows.isEmpty {
                    HStack {
                        Text("Sensitive values")
                            .font(.caption)
                            .foregroundColor(scheme.variantColor)
                        Spacer()
                        Button(revealed ? "Hide" : "Show") {
                            revealed.toggle()
                        }
                        .font(.caption)
                    }
                    .padding(.bottom, 6)
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    let shownVal = (sensitive && !revealed && !row.1.isEmpty)
                        ? String(repeating: "\u{2022}", count: min(row.1.count, 24))
                        : row.1
                    Button {
                        if !row.1.isEmpty {
                            UIPasteboard.general.string = row.1
                            appState.showToast("Copied \(row.0)")
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Text(row.0)
                                .font(.caption.weight(.medium))
                                .foregroundColor(scheme.variantColor)
                                .frame(minWidth: 96, alignment: .leading)
                            Text(shownVal.isEmpty ? "\u{2013}" : shownVal)
                                .font(devToysCodeFont)
                                .foregroundColor(scheme.inkColor)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(identifierPrefix)_\(idx)")
                    if idx < rows.count - 1 {
                        Divider().background(scheme.outlineVariantColor)
                    }
                }
            }
        }
    }
}
