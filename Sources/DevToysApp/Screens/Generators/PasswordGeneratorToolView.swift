// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct PasswordGeneratorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode = 0 // 0 Characters, 1 Passphrase, 2 PIN
    @State private var length = 16
    @State private var includeUpper = true
    @State private var includeLower = true
    @State private var includeNumbers = true
    @State private var includeSymbols = true
    @State private var symbols = passwordSymbols
    @State private var noLookalikes = false
    @State private var noRepeat = false
    @State private var minEach = 1
    @State private var wordCount = 6
    @State private var separator = "-"
    @State private var capitalize = false
    @State private var addDigit = false
    @State private var pinLength = 6
    @State private var rejectTrivial = true
    @State private var batch = 1
    @State private var words: [String] = []
    @State private var output = ""
    @State private var bits = 0.0
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private let batches = [1, 5, 10]
    private let separators = ["-", ".", "_", " "]

    private func generate() {
        error = nil
        var rng = SystemRandomNumberGenerator()
        switch mode {
        case 0:
            let sets = passwordSets(upper: includeUpper, lower: includeLower, digits: includeNumbers, symbols: includeSymbols ? symbols : nil, noLookalikes: noLookalikes)
            if sets.isEmpty {
                output = ""
                bits = 0
                error = "No character set is selected. Turn on at least one to generate a password."
                return
            }
            guard let sample = generatePassword(length: length, sets: sets, rng: &rng, minEach: minEach, noRepeat: noRepeat) else {
                output = ""
                bits = passwordBits(length: length, sets: sets, minEach: minEach, noRepeat: noRepeat)
                error = "Not enough different characters for these rules. Turn off No repeats, lower the minimum per set or shorten the password."
                return
            }
            let list: [String] = (0..<batch).map { idx in
                idx == 0 ? sample : (generatePassword(length: length, sets: sets, rng: &rng, minEach: minEach, noRepeat: noRepeat) ?? "")
            }
            output = list.joined(separator: "\n")
            bits = passwordBits(length: length, sets: sets, minEach: minEach, noRepeat: noRepeat)
        case 1:
            let pool = words.isEmpty ? loadEffWordlist() : words
            if pool.isEmpty { return }
            let list: [String] = (0..<batch).map { _ in
                generatePassphrase(words: pool, count: wordCount, separator: separator, capitalize: capitalize, addDigit: addDigit, rng: &rng)
            }
            output = list.joined(separator: "\n")
            bits = passphraseBits(listSize: pool.count, count: wordCount, addDigit: addDigit)
        default:
            let list: [String] = (0..<batch).map { _ in
                generatePin(length: pinLength, rejectTrivial: rejectTrivial, rng: &rng)
            }
            output = list.joined(separator: "\n")
            bits = entropyBits(symbols: pinLength, poolSize: 10)
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $mode, title: { $0 == 0 ? "Characters" : ($0 == 1 ? "Passphrase" : "PIN") })

            if mode == 0 {
                Stepper("Length: \(length)", value: $length, in: 4...128)
                    .foregroundColor(scheme.inkColor)
                Text("Characters")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(scheme.variantColor)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 8)], alignment: .leading, spacing: 8) {
                    ToggleChip("A\u{2013}Z", isOn: $includeUpper)
                    ToggleChip("a\u{2013}z", isOn: $includeLower)
                    ToggleChip("0\u{2013}9", isOn: $includeNumbers)
                    ToggleChip("Symbols", isOn: $includeSymbols)
                    ToggleChip("No look-alikes", isOn: $noLookalikes)
                    ToggleChip("No repeats", isOn: $noRepeat)
                }
                if includeSymbols {
                    SingleLineField("Allowed symbols", text: $symbols, identifier: "pw_symbols")
                }
                Stepper("Minimum from each set: \(minEach)", value: $minEach, in: 1...5)
                    .foregroundColor(scheme.inkColor)
                let setsCount = passwordSets(upper: includeUpper, lower: includeLower, digits: includeNumbers, symbols: includeSymbols ? symbols : nil, noLookalikes: noLookalikes).count
                if setsCount * minEach > length {
                    NoticeTextView("Length raised to \(setsCount * minEach) to fit \(minEach) from each of \(setsCount) sets.")
                }
            } else if mode == 1 {
                Stepper("Words: \(wordCount)", value: $wordCount, in: 4...10)
                    .foregroundColor(scheme.inkColor)
                SegmentedSelector(separators, selection: $separator, label: "Separator") { $0 == " " ? "Space" : $0 }
                HStack(spacing: 10) {
                    ToggleChip("Capitalize", isOn: $capitalize)
                    ToggleChip("Add a digit", isOn: $addDigit)
                }
            } else {
                Stepper("Digits: \(pinLength)", value: $pinLength, in: 4...12)
                    .foregroundColor(scheme.inkColor)
                ToggleChip("Reject 1234, 0000 and similar", isOn: $rejectTrivial)
            }

            SegmentedSelector(batches, selection: $batch, label: "How many") { "\($0)" }

            Button {
                generate()
            } label: {
                Label("Generate", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("pw_generate")

            if let err = error {
                ErrorBannerView(err)
            } else if !output.isEmpty {
                let unit = mode == 0 ? "Password" : (mode == 1 ? "Passphrase" : "PIN")
                OutputPanelView(
                    output,
                    label: batch == 1 ? unit : "\(batch) \u{00D7} \(unit)",
                    sensitive: true,
                    identifier: "pw_output"
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(strengthLabel(bits)) \u{00B7} \(String(format: "%.0f", bits)) bits")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(scheme.inkColor)
                    ProgressView(value: min(1.0, max(0.0, bits / 128.0)))
                        .tint(scheme.accentColor)
                    Text("\(crackTime(bits).prefix(1).uppercased() + crackTime(bits).dropFirst()) to guess at 10 billion guesses per second.")
                        .font(.caption)
                        .foregroundColor(scheme.variantColor)
                }
                .padding(.top, 4)
            }
        }
        .onAppear {
            if words.isEmpty { words = loadEffWordlist() }
            generate()
        }
        .onChange(of: mode) { _ in generate() }
        .onChange(of: length) { _ in generate() }
        .onChange(of: includeUpper) { _ in generate() }
        .onChange(of: includeLower) { _ in generate() }
        .onChange(of: includeNumbers) { _ in generate() }
        .onChange(of: includeSymbols) { _ in generate() }
        .onChange(of: symbols) { _ in generate() }
        .onChange(of: noLookalikes) { _ in generate() }
        .onChange(of: noRepeat) { _ in generate() }
        .onChange(of: minEach) { _ in generate() }
        .onChange(of: wordCount) { _ in generate() }
        .onChange(of: separator) { _ in generate() }
        .onChange(of: capitalize) { _ in generate() }
        .onChange(of: addDigit) { _ in generate() }
        .onChange(of: pinLength) { _ in generate() }
        .onChange(of: rejectTrivial) { _ in generate() }
        .onChange(of: batch) { _ in generate() }
    }
}
