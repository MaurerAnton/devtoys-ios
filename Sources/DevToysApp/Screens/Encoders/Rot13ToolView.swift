// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct Rot13ToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "Hello, DevToys!"
    @State private var cipher: Cipher = .caesar
    @State private var shift = 13
    @State private var key = "SECRET"
    @State private var output = ""
    @State private var error: String?
    @State private var showAllShifts = false
    @State private var shiftRows: [(Int, String)] = []

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        switch cipher {
        case .caesar:
            output = rotN(input, shift: shift)
        case .rot47:
            output = rot47(input)
        case .rot18:
            output = rot18(input)
        case .atbash:
            output = atbash(input)
        case .vigenere:
            if let res = vigenere(input, key: key, decrypt: false) {
                output = res
            } else {
                output = ""
                error = "Vigen\u{00E8}re key must contain at least one letter A\u{2013}Z."
            }
        case .xor:
            let keyBytes = Array(key.utf8)
            if keyBytes.isEmpty {
                output = ""
                error = "Enter a non-empty XOR key."
            } else {
                let bytes = Array(input.utf8)
                output = hexEncodeBytes(xorBytes(bytes, key: keyBytes))
            }
        }
        shiftRows = cipher == .caesar ? allShifts(input) : []
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            OptionPickerField("Cipher", options: Cipher.allCases, selection: $cipher) { $0.label }
            MonoTextEditor("Input", text: $input, minHeight: 110, identifier: "cipher_input")

            if cipher == .caesar {
                Stepper("Shift: \(shift)", value: $shift, in: 1...25)
                    .foregroundColor(scheme.inkColor)
                ToggleChip("Show all 25 shifts", isOn: $showAllShifts)
            } else if cipher == .vigenere {
                SingleLineField("Key", text: $key, placeholder: "SECRET", identifier: "vigenere_key")
            } else if cipher == .xor {
                SingleLineField("Key", text: $key, placeholder: "Secret key", identifier: "xor_key")
            }

            HStack(spacing: 10) {
                Button("Encrypt / Transform") { recompute() }
                    .buttonStyle(.borderedProminent)
                if cipher == .caesar || cipher == .vigenere {
                    Button("Decrypt") {
                        if cipher == .caesar {
                            input = rotN(input, shift: 26 - max(1, min(25, shift)))
                        } else if let d = vigenere(input, key: key, decrypt: true) {
                            input = d
                        }
                        recompute()
                    }
                    .buttonStyle(.bordered)
                }
            }

            if let error = error {
                ErrorBannerView(error)
            } else {
                OutputPanelView(output, label: cipher == .xor ? "Hex output" : "Output", identifier: "cipher_output")
            }

            if showAllShifts && !shiftRows.isEmpty {
                Text("All Caesar shifts")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(scheme.inkColor)
                ForEach(shiftRows, id: \.0) { item in
                    Button {
                        UIPasteboard.general.string = item.1
                        appState.showToast("Copied shift \(item.0)")
                    } label: {
                        HStack {
                            Text("+\(item.0)")
                                .font(.caption.monospaced())
                                .foregroundColor(scheme.accentColor)
                                .frame(width: 36, alignment: .leading)
                            Text(item.1)
                                .font(.footnote.monospaced())
                                .foregroundColor(scheme.inkColor)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(8)
                        .background(scheme.slabColor)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: cipher) { _ in recompute() }
        .onChange(of: shift) { _ in recompute() }
        .onChange(of: key) { _ in recompute() }
    }
}
