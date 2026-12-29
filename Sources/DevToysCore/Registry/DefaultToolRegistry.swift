// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public final class DefaultToolRegistry {
    public static func build() -> ToolRegistry {
        let tools: [DevTool] = [
            // Encoders & decoders (10)
            Base64Tool(),
            UrlEncoderTool(),
            HexEncoderTool(),
            HtmlEntityTool(),
            Rot13Tool(),
            BaseNTool(),
            GzipTool(),
            BasicAuthTool(),
            ImageBase64Tool(),
            JwtDecoderTool(),

            // Generators (5)
            UUIDTool(),
            IdGeneratorTool(),
            PasswordGeneratorTool(),
            LoremIpsumTool(),
            QrGeneratorTool(),

            // Cryptography (6)
            HashCalculatorTool(),
            HmacCalculatorTool(),
            OtpTool(),
            TextEncryptionTool(),
            KeyPairGeneratorTool(),
            X509DecoderTool(),

            // Converters (9)
            TimestampTool(),
            YamlJsonTool(),
            CronTool(),
            CsvViewerTool(),
            JsonToTypesTool(),
            NumberBaseConverterTool(),
            XmlJsonTool(),
            UnitConverterTool(),
            MathEvaluatorTool(),

            // Formatters (4)
            JsonFormatterTool(),
            SqlFormatterTool(),
            XmlFormatterTool(),

            // Text (10)
            RegexTesterTool(),
            CaseConverterTool(),
            TextDiffTool(),
            LineToolsTool(),
            MarkdownTool(),
            JsonDiffTool(),
            SemverTool(),
            FindReplaceTool(),
            ListCompareTool(),
            StringEscapeTool(),
            TextStatsTool(),
            UnicodeInspectorTool(),

            // Network & system (12)
            HttpStatusTool(),
            ChmodCalculatorTool(),
            CidrCalculatorTool(),
            IpConverterTool(),
            MacAddressTool(),
            MimeTypeTool(),
            PortReferenceTool(),
            DeviceInfoTool(),
            CheatsheetTool(),

            // Graphics (3)
            ColorPickerTool(),
            ContrastCheckerTool(),
            ColorPaletteTool()
        ]
        // Deduplicate by descriptor.id preserving order while keeping all unique tools
        var seen = Set<String>()
        var unique: [DevTool] = []
        for t in tools where seen.insert(t.descriptor.id).inserted {
            unique.append(t)
        }
        return ToolRegistry(tools: unique)
    }

    public static let shared: ToolRegistry = build()
}
