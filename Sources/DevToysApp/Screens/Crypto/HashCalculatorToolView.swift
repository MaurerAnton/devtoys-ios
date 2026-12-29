// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct HashCalculatorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "Hello, DevToys!"
    @State private var selectedAlgorithms: Set<String> = Set(defaultHashAlgorithms)
    @State private var rows: [(String, String)] = []
    @State private var error: String?
    @State private var compareTarget = ""
    @State private var compareNote = ""
    @State private var pickerShown = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        compareNote = ""
        let bytes = Array(input.utf8)
        let active = hashAlgorithms.filter { selectedAlgorithms.contains($0) }
        if active.isEmpty {
            rows = []
            return
        }
        do {
            let digests = try hashBytes(bytes, algorithms: active)
            rows = active.compactMap { algo in
                guard let d = digests[algo] else { return nil }
                return (algo, hexString(d, upper: false))
            }
            if !compareTarget.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let matched = active.contains { algo in
                    guard let d = digests[algo] else { return false }
                    return hexString(d, upper: false) == compareTarget.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                }
                compareNote = matched ? "Hash matches the pasted checksum." : "Does not match any selected algorithm."
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Text", text: $input, minHeight: 110, identifier: "hash_input")
            NoticeTextView("Encoding: UTF-8 (\(input.utf8.count) bytes)")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(hashAlgorithms, id: \.self) { algo in
                    let on = selectedAlgorithms.contains(algo)
                    Button {
                        if on { selectedAlgorithms.remove(algo) } else { selectedAlgorithms.insert(algo) }
                        recompute()
                    } label: {
                        Text(algo)
                            .font(.caption.weight(on ? .semibold : .regular))
                            .foregroundColor(on ? scheme.onAccentColor : scheme.inkColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(on ? scheme.accentColor : scheme.surfaceHigh.color)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if let err = error {
                ErrorBannerView(err)
            } else if !rows.isEmpty {
                LabeledValueSlab(rows, identifierPrefix: "hash_row")
                SingleLineField("Compare with checksum or HMAC", text: $compareTarget, placeholder: "Paste a hex digest…", identifier: "hash_compare")
                if !compareNote.isEmpty {
                    NoticeTextView(compareNote)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: compareTarget) { _ in recompute() }
    }
}
