// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct UnitConverterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var quantityName = conversionQuantities[0].name
    @State private var unitSymbol = conversionQuantities[0].defaultUnit
    @State private var input = "1"
    @State private var rows: [(String, String)] = []
    @State private var error: String?
    @State private var ambiguousText: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private var quantity: QuantityGroup {
        conversionQuantities.first { $0.name == quantityName } ?? conversionQuantities[0]
    }

    private var unit: ConvUnit {
        quantity.units.first { $0.symbol == unitSymbol } ?? quantity.units[0]
    }

    private func recompute() {
        error = nil
        rows = []
        ambiguousText = nil
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let isTime = quantity.name == "Time"
        var isoSeconds: Decimal? = nil
        if isTime {
            do {
                isoSeconds = try parseIsoDuration(trimmed)
            } catch {
                self.error = error.localizedDescription
                return
            }
        }

        let value: Decimal?
        if let sec = isoSeconds, let secUnit = quantity.units.first(where: { $0.symbol == "s" }) {
            value = convertUnit(value: sec, from: secUnit, to: unit)
        } else {
            do {
                value = try parseQuantity(trimmed)
            } catch {
                self.error = "This number is too large or too small to convert."
                return
            }
        }

        guard let v = value else {
            if isTime {
                error = "\"\(trimmed)\" is not a number or an ISO 8601 duration. Enter something like 90 or PT1H30M."
            } else {
                error = "\"\(trimmed)\" is not a number. Enter something like 1.5 or -40."
            }
            return
        }

        if isoSeconds == nil && hasAmbiguousSeparator(trimmed) {
            ambiguousText = "Read as \(v)"
        }

        var out: [(String, String)] = []
        for u in quantity.units where u.symbol != unit.symbol || isoSeconds != nil {
            let converted = convertUnit(value: v, from: unit, to: u)
            out.append(("\(u.name) (\(u.symbol))", formatQuantity(converted)))
        }
        if isTime, let secUnit = quantity.units.first(where: { $0.symbol == "s" }) {
            let secs = convertUnit(value: v, from: unit, to: secUnit)
            if let iso = isoDuration(seconds: secs) {
                out.append(("ISO 8601", iso))
            }
        }
        rows = out
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            OptionPickerField("Quantity", options: conversionQuantities, selection: $quantityName) { $0.name }
            SingleLineField("Value", text: $input, isError: error != nil, identifier: "unit_value")
            if quantity.name == "Temperature" {
                Button("Toggle sign (\u{00B1})") {
                    input = toggleSignText(input)
                    recompute()
                }
                .font(.footnote)
            }
            if let amb = ambiguousText {
                NoticeTextView(amb)
            }
            OptionPickerField("Unit", options: quantity.units, selection: $unitSymbol) { "\($0.symbol)  \($0.name)" }
            if let err = error {
                ErrorBannerView(err)
            } else if !rows.isEmpty {
                LabeledValueSlab(rows, identifierPrefix: "unit_row")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: quantityName) { _ in
            unitSymbol = quantity.defaultUnit
            recompute()
        }
        .onChange(of: unitSymbol) { _ in recompute() }
        .onChange(of: input) { _ in recompute() }
    }
}
