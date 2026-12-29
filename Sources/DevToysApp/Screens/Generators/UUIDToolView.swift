// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct UUIDToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Generate, 1 Decode
    @State private var version: UuidVersion = .v4
    @State private var count = 1
    @State private var namespaceKey = "DNS"
    @State private var customNamespace = ""
    @State private var name = "example.com"
    @State private var format: UuidFormat = .standard
    @State private var uppercase = false
    @State private var hyphens = true
    @State private var asJson = false
    @State private var generatedUUIDs: [UUID16] = []
    @State private var output = ""
    @State private var namespaceError: String?

    // Decode tab
    @State private var inspectText = ""
    @State private var inspectRows: [(String, String)] = []
    @State private var inspectError: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private let counts = [1, 5, 25, 100]

    private func generate() {
        var rng = SystemRandomNumberGenerator()
        let ns: UUID16?
        namespaceError = nil
        if namespaceKey == "Custom" {
            ns = parseUuid(customNamespace)
            if customNamespace.isEmpty {
                namespaceError = "Enter the namespace UUID."
            } else if ns == nil {
                namespaceError = "The custom namespace is not a valid UUID. Enter 32 hex digits, with or without hyphens."
            }
        } else {
            ns = parseUuid(uuidNamespaces.first { $0.0 == namespaceKey }?.1 ?? "")
        }
        if (version == .v3 || version == .v5) && ns == nil {
            generatedUUIDs = []
            output = ""
            return
        }
        let raw = generateUuids(
            version: version,
            count: count,
            namespace: ns,
            name: name,
            nowMs: Int64(Date().timeIntervalSince1970 * 1000.0),
            rng: &rng
        )
        generatedUUIDs = raw
        let formatted = raw.map { formatUuid($0, format: format, uppercase: uppercase, hyphens: hyphens) }
        output = asJson ? uuidListAsJson(formatted) : formatted.joined(separator: "\n")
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
            SegmentedSelector([0, 1], selection: $tab, title: { $0 == 0 ? "Generate" : "Decode" })
            if tab == 0 {
                OptionPickerField("Version", options: UuidVersion.allCases, selection: $version) { $0.label }
                let nameBased = version == .v3 || version == .v5
                if nameBased {
                    let nsOptions = uuidNamespaces.map { $0.0 } + ["Custom"]
                    OptionPickerField("Namespace", options: nsOptions, selection: $namespaceKey) { $0 }
                    if namespaceKey == "Custom" {
                        SingleLineField("Namespace UUID", text: $customNamespace, placeholder: "6ba7b810-9dad-11d1-80b4-00c04fd430c8", isError: !customNamespace.isEmpty && parseUuid(customNamespace) == nil, identifier: "uuid_custom_ns")
                    }
                    SingleLineField("Name", text: $name, identifier: "uuid_name")
                } else if version != .nilUuid && version != .maxUuid {
                    SegmentedSelector(counts, selection: $count, label: "How many") { "\($0)" }
                }
                SegmentedSelector(UuidFormat.allCases, selection: $format, label: "Format") { $0.label }
                HStack(spacing: 10) {
                    if format != .base64 {
                        ToggleChip("Uppercase", isOn: $uppercase)
                        ToggleChip("Hyphens", isOn: $hyphens)
                    }
                    ToggleChip("JSON array", isOn: $asJson)
                }
                HStack {
                    Button {
                        generate()
                    } label: {
                        Label("Generate", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(nameBased)
                    .accessibilityIdentifier("uuid_generate")
                }
                if let nsErr = namespaceError {
                    NoticeTextView(nsErr)
                } else if !output.isEmpty {
                    OutputPanelView(
                        output,
                        label: generatedUUIDs.count == 1 ? "UUID" : "\(generatedUUIDs.count) UUIDs",
                        identifier: "uuid_output"
                    )
                }
            } else {
                SingleLineField("UUID, ULID, KSUID, ObjectId or Snowflake", text: $inspectText, identifier: "uuid_inspect_input")
                if inspectText.isEmpty {
                    NoticeTextView("Recognizes UUID, ULID, KSUID, ObjectId and Snowflake IDs.")
                } else if let err = inspectError {
                    ErrorBannerView(err)
                } else if !inspectRows.isEmpty {
                    LabeledValueSlab(inspectRows, identifierPrefix: "uuid_inspect_row")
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
        .onChange(of: version) { _ in generate() }
        .onChange(of: count) { _ in generate() }
        .onChange(of: namespaceKey) { _ in generate() }
        .onChange(of: customNamespace) { _ in generate() }
        .onChange(of: name) { _ in generate() }
        .onChange(of: format) { _ in generate() }
        .onChange(of: uppercase) { _ in generate() }
        .onChange(of: hyphens) { _ in generate() }
        .onChange(of: asJson) { _ in generate() }
        .onChange(of: inspectText) { _ in inspect() }
    }
}
