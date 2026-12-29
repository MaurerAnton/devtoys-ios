// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct IdGeneratorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Generate, 1 Inspect
    @State private var kind: IdKind = .ulid
    @State private var count = 1
    @State private var nanoSize = 21
    @State private var alphabetKey = "URL"
    @State private var customAlphabet = ""
    @State private var discordEpoch = true
    @State private var machineText = "0"
    @State private var tokenBytes = 32
    @State private var encoding: TokenEncoding = .base64Url
    @State private var prefix = ""
    @State private var output = ""
    @State private var error: String?
    @State private var entropyNote = ""

    // Inspect tab
    @State private var inspectText = ""
    @State private var inspectRows: [(String, String)] = []
    @State private var inspectError: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private let counts = [1, 5, 10, 25]
    private let byteOptions = [16, 20, 32, 64]
    private let alphabetOptions = [
        ("URL", "URL-safe", nanoIdUrlAlphabet),
        ("ALNUM", "Alphanumeric", base62Alphabet),
        ("HEX", "Hex", "0123456789abcdef"),
        ("DIGITS", "Numbers", "0123456789"),
        ("NO_LOOKALIKES", "No look-alikes", nanoIdNoLookalikesAlphabet),
        ("CUSTOM", "Custom", "")
    ]

    private func generate() {
        error = nil
        entropyNote = ""
        let alphabet: String
        if alphabetKey == "CUSTOM" {
            alphabet = nanoAlphabet(customAlphabet)
        } else {
            alphabet = alphabetOptions.first { $0.0 == alphabetKey }?.2 ?? nanoIdUrlAlphabet
        }
        let machine = Int(machineText).flatMap { (0...1023).contains($0) ? $0 : nil }

        if kind == .nanoId && alphabet.count < 2 {
            error = "The custom alphabet needs at least 2 different characters. Spaces and emoji do not count."
            output = ""
            return
        }
        if kind == .snowflake && machine == nil {
            error = "Machine ID must be a whole number from 0 to 1023."
            output = ""
            return
        }
        let opts = IdOptions(
            nanoSize: nanoSize,
            alphabet: alphabet,
            snowflakeEpoch: discordEpoch ? discordEpochMs : twitterEpochMs,
            machine: machine ?? 0,
            tokenBytes: tokenBytes,
            encoding: encoding,
            prefix: String(prefix.prefix(32))
        )
        var rng = SystemRandomNumberGenerator()
        let list = generateIds(kind: kind, count: count, options: opts, nowMs: Int64(Date().timeIntervalSince1970 * 1000.0), rng: &rng)
        output = list.joined(separator: "\n")
        if kind == .nanoId || kind == .token {
            let bits = kind == .nanoId ? idEntropyBits(size: nanoSize, alphabetSize: alphabet.count) : Double(tokenBytes) * 8.0
            entropyNote = String(format: "%.0f bits of entropy. 1%% collision chance after about %@ IDs.", bits, roughCount(idsForOnePercentCollision(bits: bits)))
        }
    }

    private func inspect() {
        inspectError = nil
        inspectRows = []
        let trimmed = inspectText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            inspectRows = try inspectId(trimmed)
        } catch {
            inspectError = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $tab, title: { $0 == 0 ? "Generate" : "Inspect" })
            if tab == 0 {
                OptionPickerField("Type", options: IdKind.allCases, selection: $kind) { $0.label }
                if kind == .nanoId {
                    OptionPickerField("Alphabet", options: alphabetOptions.map { $0.0 }, selection: $alphabetKey) { key in
                        alphabetOptions.first { $0.0 == key }?.1 ?? key
                    }
                    if alphabetKey == "CUSTOM" {
                        SingleLineField("Custom alphabet", text: $customAlphabet, isError: error != nil, identifier: "id_custom_alphabet")
                    }
                    Stepper("Size: \(nanoSize)", value: $nanoSize, in: 4...64)
                        .foregroundColor(scheme.inkColor)
                } else if kind == .snowflake {
                    SegmentedSelector([true, false], selection: $discordEpoch, label: "Epoch") { $0 ? "Discord" : "Twitter" }
                    SingleLineField("Machine ID (0-1023)", text: $machineText, isError: Int(machineText) == nil, identifier: "snowflake_machine")
                } else if kind == .token {
                    SegmentedSelector(byteOptions, selection: $tokenBytes, label: "Bytes") { "\($0)" }
                    OptionPickerField("Encoding", options: TokenEncoding.allCases, selection: $encoding) { $0.label }
                    SingleLineField("Prefix", text: $prefix, placeholder: "sk_live_", identifier: "token_prefix")
                }

                SegmentedSelector(counts, selection: $count, label: "How many") { "\($0)" }
                Button {
                    generate()
                } label: {
                    Label("Generate", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                .disabled(kind == .nanoId && alphabetKey == "CUSTOM" && nanoAlphabet(customAlphabet).count < 2)
                .accessibilityIdentifier("id_generate")

                if let err = error {
                    ErrorBannerView(err)
                } else {
                    if !entropyNote.isEmpty {
                        NoticeTextView(entropyNote)
                    }
                    OutputPanelView(
                        output,
                        label: count == 1 ? kind.label : "\(count) \u{00D7} \(kind.label)",
                        sensitive: kind == .token || kind == .nanoId,
                        identifier: "id_output"
                    )
                }
            } else {
                SingleLineField("Paste an ID to inspect", text: $inspectText, identifier: "id_inspect_input")
                if inspectText.isEmpty {
                    NoticeTextView("Recognizes UUID, ULID, KSUID, ObjectId and Snowflake IDs.")
                } else if let err = inspectError {
                    ErrorBannerView(err)
                } else if !inspectRows.isEmpty {
                    LabeledValueSlab(inspectRows, identifierPrefix: "id_inspect_row")
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared {
                inspectText = t
                tab = 1
                inspect()
            } else {
                generate()
            }
        }
        .onChange(of: kind) { _ in generate() }
        .onChange(of: count) { _ in generate() }
        .onChange(of: nanoSize) { _ in generate() }
        .onChange(of: alphabetKey) { _ in generate() }
        .onChange(of: customAlphabet) { _ in generate() }
        .onChange(of: discordEpoch) { _ in generate() }
        .onChange(of: machineText) { _ in generate() }
        .onChange(of: tokenBytes) { _ in generate() }
        .onChange(of: encoding) { _ in generate() }
        .onChange(of: prefix) { _ in generate() }
        .onChange(of: inspectText) { _ in inspect() }
    }
}
