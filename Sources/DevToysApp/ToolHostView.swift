// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct ToolHostView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let toolId: String

    public var body: some View {
        if let tool = appState.registry.toolById(toolId) {
            toolContent(tool)
                .onAppear {
                    appState.settings.addRecent(toolId)
                }
        } else {
            VStack(spacing: 8) {
                Text("Tool not found")
                    .font(.headline)
                    .foregroundColor(scheme.inkColor)
                Text(toolId)
                    .font(.footnote)
                    .foregroundColor(scheme.variantColor)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(scheme.bgColor.ignoresSafeArea())
        }
    }

    @ViewBuilder
    private func toolContent(_ tool: DevTool) -> some View {
        switch tool.descriptor.id {
        // Encoders & decoders
        case "base64": Base64ToolView(descriptor: tool.descriptor)
        case "url": UrlEncoderToolView(descriptor: tool.descriptor)
        case "hex": HexEncoderToolView(descriptor: tool.descriptor)
        case "html-entity": HtmlEntityToolView(descriptor: tool.descriptor)
        case "rot13": Rot13ToolView(descriptor: tool.descriptor)
        case "base-n": BaseNToolView(descriptor: tool.descriptor)
        case "gzip": GzipToolView(descriptor: tool.descriptor)
        case "basic-auth": BasicAuthToolView(descriptor: tool.descriptor)
        case "image-base64": ImageBase64ToolView(descriptor: tool.descriptor)
        case "jwt": JwtDecoderToolView(descriptor: tool.descriptor)

        // Generators
        case "uuid": UUIDToolView(descriptor: tool.descriptor)
        case "id-gen": IdGeneratorToolView(descriptor: tool.descriptor)
        case "password-gen": PasswordGeneratorToolView(descriptor: tool.descriptor)
        case "lorem-ipsum": LoremIpsumToolView(descriptor: tool.descriptor)
        case "qr-gen": QrGeneratorToolView(descriptor: tool.descriptor)

        // Cryptography
        case "hash": HashCalculatorToolView(descriptor: tool.descriptor)
        case "hmac": HmacCalculatorToolView(descriptor: tool.descriptor)
        case "otp": OtpToolView(descriptor: tool.descriptor)
        case "encrypt": TextEncryptionToolView(descriptor: tool.descriptor)
        case "keypair": KeyPairGeneratorToolView(descriptor: tool.descriptor)
        case "x509": X509DecoderToolView(descriptor: tool.descriptor)

        // Converters
        case "timestamp": TimestampToolView(descriptor: tool.descriptor)
        case "yaml-json": YamlJsonToolView(descriptor: tool.descriptor)
        case "cron": CronToolView(descriptor: tool.descriptor)
        case "csv-viewer": CsvViewerToolView(descriptor: tool.descriptor)
        case "json-types": JsonTypesToolView(descriptor: tool.descriptor)
        case "base-converter": NumberBaseConverterToolView(descriptor: tool.descriptor)
        case "xml-json": XmlJsonToolView(descriptor: tool.descriptor)
        case "unit-converter": UnitConverterToolView(descriptor: tool.descriptor)
        case "math-evaluator": MathEvaluatorToolView(descriptor: tool.descriptor)

        // Formatters
        case "json-formatter": JsonFormatterToolView(descriptor: tool.descriptor)
        case "sql-formatter": SqlFormatterToolView(descriptor: tool.descriptor)
        case "xml-formatter": XmlFormatterToolView(descriptor: tool.descriptor)

        // Text
        case "regex": RegexTesterToolView(descriptor: tool.descriptor)
        case "case": CaseConverterToolView(descriptor: tool.descriptor)
        case "text-diff": TextDiffToolView(descriptor: tool.descriptor)
        case "line-tools": LineToolsToolView(descriptor: tool.descriptor)
        case "markdown": MarkdownToolView(descriptor: tool.descriptor)
        case "json-diff": JsonDiffToolView(descriptor: tool.descriptor)
        case "semver": SemverToolView(descriptor: tool.descriptor)
        case "find-replace": FindReplaceToolView(descriptor: tool.descriptor)
        case "list-compare": ListCompareToolView(descriptor: tool.descriptor)
        case "string-escape": StringEscapeToolView(descriptor: tool.descriptor)
        case "text-stats": TextStatsToolView(descriptor: tool.descriptor)
        case "unicode-inspector": UnicodeInspectorToolView(descriptor: tool.descriptor)

        // Network & system
        case "http-status": HttpStatusToolView(descriptor: tool.descriptor)
        case "chmod": ChmodCalculatorToolView(descriptor: tool.descriptor)
        case "cidr": CidrCalculatorToolView(descriptor: tool.descriptor)
        case "ip-converter": IpConverterToolView(descriptor: tool.descriptor)
        case "mac": MacAddressToolView(descriptor: tool.descriptor)
        case "mime-types": MimeTypeToolView(descriptor: tool.descriptor)
        case "port-reference": PortReferenceToolView(descriptor: tool.descriptor)
        case "device-info": DeviceInfoToolView(descriptor: tool.descriptor)
        case "cheatsheet": CheatsheetToolView(descriptor: tool.descriptor)

        // Graphics
        case "color-picker": ColorPickerToolView(descriptor: tool.descriptor)
        case "contrast-checker": ContrastCheckerToolView(descriptor: tool.descriptor)
        case "color-palette": ColorPaletteToolView(descriptor: tool.descriptor)

        default:
            ToolScaffoldView(descriptor: tool.descriptor) {
                Text("Open this tool from the Tools list.")
                    .foregroundColor(scheme.variantColor)
            }
        }
    }
}
