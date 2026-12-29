// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct MonoTextEditor: View {
    @Environment(\.devtoysScheme) private var scheme
    let label: String
    @Binding var text: String
    var minHeight: CGFloat = 100
    var readOnly: Bool = false
    var identifier: String? = nil
    var isError: Bool = false

    public init(_ label: String, text: Binding<String>, minHeight: CGFloat = 100, readOnly: Bool = false, identifier: String? = nil, isError: Bool = false) {
        self.label = label
        self._text = text
        self.minHeight = minHeight
        self.readOnly = readOnly
        self.identifier = identifier
        self.isError = isError
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(scheme.variantColor)
            if readOnly {
                ScrollView(.vertical) {
                    Text(text.isEmpty ? " " : text)
                        .font(devToysCodeFont)
                        .foregroundColor(scheme.inkColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(10)
                }
                .frame(minHeight: minHeight)
                .background(scheme.slabColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isError ? scheme.errorColor : scheme.outlineVariantColor, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityIdentifier(identifier ?? "editor_\(label)")
            } else {
                TextEditor(text: $text)
                    .font(devToysCodeFont)
                    .foregroundColor(scheme.inkColor)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(minHeight: minHeight)
                    .background(scheme.surfaceColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isError ? scheme.errorColor : scheme.outlineColor, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier(identifier ?? "editor_\(label)")
            }
        }
    }
}

public struct NumberedTextEditor: View {
    @Environment(\.devtoysScheme) private var scheme
    let label: String
    @Binding var text: String
    var minHeight: CGFloat = 160
    var readOnly: Bool = false
    var identifier: String? = nil

    private var lineNumbersText: String {
        let count = max(1, countLines(text))
        let cap = min(count, 999)
        return (1...cap).map(String.init).joined(separator: "\n")
    }

    public init(_ label: String, text: Binding<String>, minHeight: CGFloat = 160, readOnly: Bool = false, identifier: String? = nil) {
        self.label = label
        self._text = text
        self.minHeight = minHeight
        self.readOnly = readOnly
        self.identifier = identifier
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(scheme.variantColor)
            HStack(alignment: .top, spacing: 0) {
                Text(lineNumbersText)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(scheme.variantColor)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 34, alignment: .trailing)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                    .background(scheme.surfaceHigh.color)
                if readOnly {
                    ScrollView(.vertical) {
                        Text(text.isEmpty ? " " : text)
                            .font(devToysCodeFont)
                            .foregroundColor(scheme.inkColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(8)
                    }
                    .accessibilityIdentifier(identifier ?? "numbered_out")
                } else {
                    TextEditor(text: $text)
                        .font(devToysCodeFont)
                        .foregroundColor(scheme.inkColor)
                        .scrollContentBackground(.hidden)
                        .padding(4)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier(identifier ?? "numbered_in")
                }
            }
            .frame(minHeight: minHeight)
            .background(readOnly ? scheme.slabColor : scheme.surfaceColor)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(scheme.outlineColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

public struct SingleLineField: View {
    @Environment(\.devtoysScheme) private var scheme
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var isSecure: Bool = false
    var showToggle: Bool = false
    var isError: Bool = false
    var identifier: String? = nil
    @State private var revealed = false

    public init(_ label: String, text: Binding<String>, placeholder: String = "", isSecure: Bool = false, showToggle: Bool = false, isError: Bool = false, identifier: String? = nil) {
        self.label = label
        self._text = text
        self.placeholder = placeholder
        self.isSecure = isSecure
        self.showToggle = showToggle
        self.isError = isError
        self.identifier = identifier
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(isError ? scheme.errorColor : scheme.variantColor)
            HStack {
                Group {
                    if isSecure && !revealed {
                        SecureField(placeholder.isEmpty ? label : placeholder, text: $text)
                    } else {
                        TextField(placeholder.isEmpty ? label : placeholder, text: $text)
                    }
                }
                .font(.system(.subheadline, design: .monospaced))
                .foregroundColor(scheme.inkColor)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier(identifier ?? "field_\(label)")

                if isSecure && showToggle {
                    Button {
                        revealed.toggle()
                    } label: {
                        Image(systemName: revealed ? "eye.slash" : "eye")
                            .foregroundColor(scheme.variantColor)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(scheme.surfaceColor)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isError ? scheme.errorColor : scheme.outlineColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

public struct SegmentedSelector<T: Hashable>: View {
    @Environment(\.devtoysScheme) private var scheme
    let options: [T]
    @Binding var selection: T
    let title: (T) -> String
    var label: String? = nil

    public init(_ options: [T], selection: Binding<T>, label: String? = nil, title: @escaping (T) -> String) {
        self.options = options
        self._selection = selection
        self.label = label
        self.title = title
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let label = label {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(scheme.variantColor)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(options, id: \.self) { opt in
                        let active = opt == selection
                        Button {
                            selection = opt
                        } label: {
                            Text(title(opt))
                                .font(.footnote.weight(active ? .semibold : .regular))
                                .foregroundColor(active ? scheme.onAccentColor : scheme.inkColor)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(active ? scheme.accentColor : scheme.surfaceHigh.color)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule().stroke(active ? scheme.accentColor : scheme.outlineColor, lineWidth: 1)
                                )
                        }
                        .accessibilityIdentifier("seg_\(title(opt))")
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }
}

public struct OptionPickerField<T: Hashable>: View {
    @Environment(\.devtoysScheme) private var scheme
    let label: String
    let options: [T]
    @Binding var selection: T
    let display: (T) -> String

    public init(_ label: String, options: [T], selection: Binding<T>, display: @escaping (T) -> String) {
        self.label = label
        self.options = options
        self._selection = selection
        self.display = display
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(scheme.variantColor)
            Menu {
                ForEach(options, id: \.self) { opt in
                    Button {
                        selection = opt
                    } label: {
                        if opt == selection {
                            Label(display(opt), systemImage: "checkmark")
                        } else {
                            Text(display(opt))
                        }
                    }
                }
            } label: {
                HStack {
                    Text(display(selection))
                        .font(.subheadline)
                        .foregroundColor(scheme.inkColor)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundColor(scheme.variantColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(scheme.surfaceColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(scheme.outlineColor, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .accessibilityIdentifier("select_\(label)")
        }
    }
}

public struct ToggleChip: View {
    @Environment(\.devtoysScheme) private var scheme
    let title: String
    @Binding var isOn: Bool

    public init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }

    public var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Text(title)
                .font(.footnote.weight(isOn ? .semibold : .regular))
                .foregroundColor(isOn ? scheme.onAccentColor : scheme.inkColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isOn ? scheme.accentColor : scheme.surfaceHigh.color)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(isOn ? scheme.accentColor : scheme.outlineColor, lineWidth: 1)
                )
        }
        .accessibilityIdentifier("chip_\(title)")
    }
}
