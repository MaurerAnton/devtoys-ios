// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct ChmodCalculatorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Checkboxes, 1 Symbolic/Octal input
    @State private var isDirectory = false
    @State private var readOwner = true, writeOwner = true, execOwner = true
    @State private var readGroup = true, writeGroup = false, execGroup = true
    @State private var readOther = true, writeOther = false, execOther = true
    @State private var setUid = false, setGid = false, sticky = false
    @State private var literalInput = "755"
    @State private var exprInput = "u+x,g-w"
    @State private var exprResult = ""

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private var computedMode: Int {
        var m = 0
        if readOwner { m |= 0o400 }
        if writeOwner { m |= 0o200 }
        if execOwner { m |= 0o100 }
        if readGroup { m |= 0o040 }
        if writeGroup { m |= 0o020 }
        if execGroup { m |= 0o010 }
        if readOther { m |= 0o004 }
        if writeOther { m |= 0o002 }
        if execOther { m |= 0o001 }
        if setUid && !isDirectory { m |= 0o4000 }
        if setGid { m |= 0o2000 }
        if sticky { m |= 0o1000 }
        return m
    }

    private func applyFromLiteral() {
        if let parsed = parseChmodLiteral(literalInput) {
            let m = parsed.mode
            readOwner = (m & 0o400) != 0
            writeOwner = (m & 0o200) != 0
            execOwner = (m & 0o100) != 0
            readGroup = (m & 0o040) != 0
            writeGroup = (m & 0o020) != 0
            execGroup = (m & 0o010) != 0
            readOther = (m & 0o004) != 0
            writeOther = (m & 0o002) != 0
            execOther = (m & 0o001) != 0
            setUid = (m & 0o4000) != 0
            setGid = (m & 0o2000) != 0
            sticky = (m & 0o1000) != 0
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $tab, title: { $0 == 0 ? "Permissions" : "Octal & chmod" })
            if tab == 0 {
                ToggleChip(isDirectory ? "Directory" : "File", isOn: $isDirectory)

                SlabBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Owner / Group / Other")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(scheme.variantColor)
                        HStack {
                            Text("").frame(width: 64)
                            Text("Read").frame(maxWidth: .infinity)
                            Text("Write").frame(maxWidth: .infinity)
                            Text("Exec").frame(maxWidth: .infinity)
                        }
                        .font(.caption)
                        .foregroundColor(scheme.variantColor)

                        permissionRow(label: "Owner", r: $readOwner, w: $writeOwner, x: $execOwner)
                        Divider().background(scheme.outlineVariantColor)
                        permissionRow(label: "Group", r: $readGroup, w: $writeGroup, x: $execGroup)
                        Divider().background(scheme.outlineVariantColor)
                        permissionRow(label: "Other", r: $readOther, w: $writeOther, x: $execOther)
                    }
                }

                HStack(spacing: 8) {
                    if !isDirectory {
                        ToggleChip("SUID", isOn: $setUid)
                    }
                    ToggleChip("SGID", isOn: $setGid)
                    ToggleChip("Sticky", isOn: $sticky)
                }

                let mode = computedMode
                let octal = octalMode(mode)
                let sym = chmodSymbolic(mode)
                LabeledValueSlab([
                    ("Octal", octal),
                    ("Symbolic", sym),
                    ("Command (file)", "chmod \(octal) file"),
                    ("Command (recursive dir)", "chmod -R \(octal) dir")
                ], identifierPrefix: "chmod_row")
            } else {
                SingleLineField("Octal or symbolic mode", text: $literalInput, placeholder: "755, 0644, -rwxr-xr-x", identifier: "chmod_literal")
                Button("Parse mode") { applyFromLiteral() }
                    .buttonStyle(.bordered)
                NoticeTextView("Parsed octal: \(octalMode(computedMode)) \u{00B7} \(chmodSymbolic(computedMode))")

                SingleLineField("Apply chmod expression (e.g. u+x,g-w,o=r)", text: $exprInput, identifier: "chmod_expr")
                Button("Apply to current mode") {
                    if let next = applyChmodExpression(exprInput, start: computedMode, isDirectory: isDirectory) {
                        literalInput = octalMode(next)
                        exprResult = "Result: \(octalMode(next)) (\(chmodSymbolic(next)))"
                        applyFromLiteral()
                    } else {
                        exprResult = "Invalid chmod expression."
                    }
                }
                .buttonStyle(.borderedProminent)
                if !exprResult.isEmpty {
                    NoticeTextView(exprResult)
                }
            }
        }
    }

    private func permissionRow(label: String, r: Binding<Bool>, w: Binding<Bool>, x: Binding<Bool>) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(scheme.inkColor)
                .frame(width: 64, alignment: .leading)
            Toggle("R", isOn: r).labelsHidden().frame(maxWidth: .infinity)
            Toggle("W", isOn: w).labelsHidden().frame(maxWidth: .infinity)
            Toggle("X", isOn: x).labelsHidden().frame(maxWidth: .infinity)
        }
        .tint(scheme.accentColor)
    }
}
