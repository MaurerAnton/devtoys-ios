// SPDX-License-Identifier: AGPL-3.0-only
# Parity Mapping: DevToys Android -> DevToys iOS

- **Upstream repository:** `https://github.com/Cir0cuit/devtoys-android`
- **Upstream commit:** `94fe7d44edcf853e731f75c2b9ef47e2ae0480a1`
- **Upstream main Kotlin LOC:** 29,203 (Apache-2.0)
- **iOS port license:** `AGPL-3.0-only` (original Apache-2.0 attribution preserved in `NOTICE`)

## 1. All 57 Tools Mapping (File-by-File)

| # | Tool ID | Upstream Kotlin Source | DevToysCore Engine | SwiftUI Screen | Upstream Test | Swift Test |
|---|---|---|---|---|---|---|
| 1 | `base64` | `tools/encoders/.../Base64Tool.kt`, `Bytes.kt` | `Tools/Encoders/Base64Codec.swift`, `Bytes.swift` | `Screens/Encoders/Base64ToolView.swift` | `Base64CodecTest.kt` | `EncodersTests.testBase64RoundTripAndVariants` |
| 2 | `url` | `tools/encoders/.../UrlEncoderTool.kt` | `Tools/Encoders/UrlCodec.swift` | `Screens/Encoders/UrlEncoderToolView.swift` | `UrlCodecTest.kt` | `EncodersTests.testUrlEncodeDecodeAndParsing` |
| 3 | `hex` | `tools/encoders/.../HexEncoderTool.kt` | `Tools/Encoders/HexCodec.swift` | `Screens/Encoders/HexEncoderToolView.swift` | `HexCodecTest.kt` | `EncodersTests.testHexFormatsAndLenientDecode` |
| 4 | `html-entity` | `tools/encoders/.../HtmlEntityTool.kt`, `HtmlEntityData.kt` | `Tools/Encoders/HtmlEntityCodec.swift`, `HtmlEntityData.swift` | `Screens/Encoders/HtmlEntityToolView.swift` | `HtmlEntityCodecTest.kt` | `EncodersTests.testHtmlEntityEncodeDecodeAndSearch` |
| 5 | `rot13` | `tools/encoders/.../Rot13Tool.kt` | `Tools/Encoders/Rot13Cipher.swift` | `Screens/Encoders/Rot13ToolView.swift` | `Rot13Test.kt` | `EncodersTests.testRotAndCiphers` |
| 6 | `base-n` | `tools/encoders/.../BaseNTool.kt` | `Tools/Encoders/BaseNCodec.swift` | `Screens/Encoders/BaseNToolView.swift` | `BaseNCodecTest.kt` | `EncodersTests.testBase32RFC4648`, `testBase32Hex`, `testBase58Bitcoin`, `testAscii85AndZ85AndBase36RoundTrip` |
| 7 | `gzip` | `tools/encoders/.../GzipTool.kt` | `Tools/Encoders/GzipCodec.swift` | `Screens/Encoders/GzipToolView.swift` | `GzipCodecTest.kt` | `EncodersTests.testGzipZlibDeflateRoundTrips` |
| 8 | `basic-auth` | `tools/reference/.../BasicAuthTool.kt` | `Tools/Reference/BasicAuth.swift` | `Screens/Encoders/BasicAuthToolView.swift` | `ReferenceLogicTest.kt` | `ReferenceToolsTests.testBasicAuthEncodeDecodeAndValidation` |
| 9 | `image-base64` | `tools/encoders/.../ImageBase64Tool.kt` | `Tools/Encoders/ImageBase64.swift` | `Screens/Encoders/ImageBase64ToolView.swift` | `ImageBase64Test` | `EncodersTests.testImageBase64AndExifTransform` |
| 10 | `jwt` | `tools/developer/.../JwtDecoderTool.kt`, `JwtLogic.kt` | `Tools/Developer/JwtEngine.swift` | `Screens/Encoders/JwtDecoderToolView.swift` | `JwtLogicTest.kt` | `CryptoTests.testJwtDecodeSignAndVerifyHS256` |
| 11 | `uuid` | `tools/generators/.../UUIDTool.kt`, `IdCodecs.kt` | `Tools/Generators/IdCodecs.swift` | `Screens/Generators/UUIDToolView.swift` | `IdCodecsTest.kt` | `GeneratorsTests.testUuidVersionsFormatAndKnownNameVectors` |
| 12 | `id-gen` | `tools/generators/.../IdGeneratorTool.kt`, `IdCodecs.kt` | `Tools/Generators/IdCodecs.swift` | `Screens/Generators/IdGeneratorToolView.swift` | `IdCodecsTest.kt` | `GeneratorsTests.testUlidNanoIdKsuidSnowflakeAndInspector` |
| 13 | `password-gen` | `tools/generators/.../PasswordGeneratorTool.kt` | `Tools/Generators/PasswordGenerator.swift` | `Screens/Generators/PasswordGeneratorToolView.swift` | `PasswordGeneratorTest.kt`, `PasswordModesTest.kt` | `GeneratorsTests.testPasswordSetsEntropyBitsAndConstraints`, `testPassphraseAndPinGeneration` |
| 14 | `lorem-ipsum` | `tools/generators/.../LoremIpsumTool.kt` | `Tools/Generators/LoremIpsum.swift` | `Screens/Generators/LoremIpsumToolView.swift` | `LoremBlocksTest.kt`, `LoremIpsumTest.kt` | `GeneratorsTests.testLoremIpsumUnitsAndFormats` |
| 15 | `qr-gen` | `tools/generators/.../QrGeneratorTool.kt`, `BarcodeCodec.kt`, `BarcodePayloads.kt`, `BarcodeScan.kt`, `DataMatrixEncoder.kt` | `Tools/Generators/BarcodePayloads.swift`, `QrBarcode.swift` | `Screens/Generators/QrGeneratorToolView.swift` | `BarcodeCodecTest.kt`, `BarcodePayloadsTest.kt`, `BarcodeScanTest.kt` | `GeneratorsTests.testBarcodePayloadBuildersAndScanDescription`, `testBarcodeValidationGtinCheckDigitAndPacking` |
| 16 | `hash` | `tools/crypto/.../HashCalculatorTool.kt` | `Tools/Crypto/HashCalculator.swift` | `Screens/Crypto/HashCalculatorToolView.swift` | `HashCalculatorTest.kt` | `CryptoTests.testHashKnownVectors`, `testChecksumVerification` |
| 17 | `hmac` | `tools/crypto/.../HmacCalculatorTool.kt` | `Tools/Crypto/HmacCalculator.swift` | `Screens/Crypto/HmacCalculatorToolView.swift` | `HmacCalculatorTest.kt` | `CryptoTests.testHmacSha256KnownVector` |
| 18 | `otp` | `tools/crypto/.../OtpTool.kt` | `Tools/Crypto/OtpEngine.swift` | `Screens/Crypto/OtpToolView.swift` | `OtpTest.kt` | `CryptoTests.testHotpAndTotpRFC4226And6238` |
| 19 | `encrypt` | `tools/crypto/.../TextEncryptionTool.kt` | `Tools/Crypto/TextEncryption.swift` | `Screens/Crypto/TextEncryptionToolView.swift` | `TextEncryptionTest.kt` | `CryptoTests.testAesGcmAndCbcRoundTrip` |
| 20 | `keypair` | `tools/crypto/.../KeyPairGeneratorTool.kt` | `Tools/Crypto/KeyPairGenerator.swift` | `Screens/Crypto/KeyPairGeneratorToolView.swift` | `KeyPairGeneratorTest.kt` | `CryptoTests.testKeyPairGenerationPemJwkAndSsh` |
| 21 | `x509` | `tools/crypto/.../X509DecoderTool.kt` | `Tools/Crypto/X509Decoder.swift` | `Screens/Crypto/X509DecoderToolView.swift` | `X509DecoderTest.kt` | `CryptoTests.testX509DecodesSelfSignedCertificate` |
| 22 | `timestamp` | `tools/developer/.../TimestampTool.kt`, `DateMath.kt` | `Tools/Developer/DateMath.swift` | `Screens/Converters/TimestampToolView.swift` | `DateMathTest.kt`, `TimestampParseTest.kt` | `DeveloperToolsTests.testTimestampParseAndFormats` |
| 23 | `yaml-json` | `tools/data/.../YamlJsonTool.kt` | `Tools/Data/YamlEngine.swift` | `Screens/Converters/YamlJsonToolView.swift` | `JsonToYamlTest.kt` | `DataToolsTests.testYamlJsonConversion` |
| 24 | `cron` | `tools/developer/.../CronTool.kt`, `CronLogic.kt` | `Tools/Developer/CronEngine.swift` | `Screens/Converters/CronToolView.swift` | `CronLogicTest.kt` | `DeveloperToolsTests.testCronParsingNextRunsSnippetsAndDescription` |
| 25 | `csv-viewer` | `tools/data/.../CsvViewerTool.kt` | `Tools/Data/CsvViewer.swift` | `Screens/Converters/CsvViewerToolView.swift` | `CsvParserTest.kt` | `DataToolsTests.testCsvParsingDetectionAndExports` |
| 26 | `json-types` | `tools/developer/.../JsonToTypesTool.kt`, `JsonTypes.kt` | `Tools/Developer/JsonTypes.swift` | `Screens/Converters/JsonTypesToolView.swift` | `JsonToTypesTest.kt` | `DeveloperToolsTests.testJsonToTypesMultipleLanguages` |
| 27 | `base-converter` | `tools/encoders/.../NumberBaseConverterTool.kt` | `Tools/Encoders/NumberBaseConverter.swift`, `Base/BigInt.swift` | `Screens/Converters/NumberBaseConverterToolView.swift` | `NumberBaseParseTest.kt` | `EncodersTests.testNumberBaseConversionAndTwoComplement` |
| 28 | `xml-json` | `tools/data/.../XmlJsonTool.kt` | `Tools/Data/XmlJson.swift` | `Screens/Converters/XmlJsonToolView.swift` | `XmlJsonTest.kt` | `DataToolsTests.testXmlJsonRoundTrip` |
| 29 | `unit-converter` | `tools/reference/.../UnitConverterTool.kt` | `Tools/Reference/UnitConverter.swift` | `Screens/Converters/UnitConverterToolView.swift` | `UnitConverterTest.kt` | `ReferenceToolsTests.testUnitConverterQuantitiesTemperaturesAndDuration` |
| 30 | `math-evaluator` | `tools/reference/.../MathEvaluatorTool.kt` | `Tools/Reference/MathEvaluator.swift` | `Screens/Converters/MathEvaluatorToolView.swift` | `MathEvaluatorTest.kt` | `ReferenceToolsTests.testMathEvaluatorPrecedenceRadixAndBitwise` |
| 31 | `json-formatter` | `tools/data/.../JsonFormatterTool.kt`, `JsonLogic.kt` | `Tools/Data/JsonFormatter.swift`, `JsonLogic.swift` | `Screens/Formatters/JsonFormatterToolView.swift` | `JsonLogicTest.kt` | `DataToolsTests.testJsonFormatMinifySortAndLenient` |
| 32 | `sql-formatter` | `tools/data/.../SqlFormatterTool.kt` | `Tools/Data/SqlFormatter.swift` | `Screens/Formatters/SqlFormatterToolView.swift` | `SqlFormatterTest.kt` | `DataToolsTests.testSqlFormatAndMinify` |
| 33 | `xml-formatter` | `tools/data/.../XmlFormatterTool.kt` | `Tools/Data/XmlEngine.swift` | `Screens/Formatters/XmlFormatterToolView.swift` | `XmlFormatterTest.kt` | `DataToolsTests.testXmlFormatMinifyAndXPath` |
| 34 | `regex` | `tools/developer/.../RegexTesterTool.kt`, `RegexLogic.kt` | `Tools/Developer/RegexEngine.swift` | `Screens/Text/RegexTesterToolView.swift` | `RegexEvaluateTest.kt` | `DeveloperToolsTests.testRegexMatchReplaceSplitAndCode` |
| 35 | `case` | `tools/text/.../CaseConverterTool.kt` | `Tools/Text/CaseConverter.swift` | `Screens/Text/CaseConverterToolView.swift` | `CaseConverterTest.kt` | `TextToolsTests.testCaseConversionsAndDetection` |
| 36 | `text-diff` | `tools/text/.../TextDiffTool.kt` | `Tools/Text/TextDiff.swift` | `Screens/Text/TextDiffToolView.swift` | `TextDiffTest.kt` | `TextToolsTests.testTextDiffAndUnifiedPatch` |
| 37 | `line-tools` | `tools/text/.../LineToolsTool.kt` | `Tools/Text/LineTools.swift` | `Screens/Text/LineToolsToolView.swift` | `LineToolsTest.kt` | `TextToolsTests.testLineOperations` |
| 38 | `markdown` | `tools/developer/.../MarkdownTool.kt`, `MarkdownFormatting.kt` | `Tools/Developer/MarkdownEngine.swift` | `Screens/Text/MarkdownToolView.swift` | `MarkdownFootnotesTest.kt`, `MarkdownFormattingTest.kt` | `DeveloperToolsTests.testMarkdownToHTMLAndFormatting` |
| 39 | `json-diff` | `tools/data/.../JsonDiffTool.kt` | `Tools/Data/JsonDiff.swift` | `Screens/Text/JsonDiffToolView.swift` | `JsonLogicTest.kt` | `DataToolsTests.testJsonDiffDetectsChangesAndArrayOrder` |
| 40 | `semver` | `tools/developer/.../SemverTool.kt`, `Semver.kt` | `Tools/Developer/SemverEngine.swift` | `Screens/Text/SemverToolView.swift` | `SemverTest.kt` | `DeveloperToolsTests.testSemverCompareRangeAndSort` |
| 41 | `find-replace` | `tools/text/.../FindReplaceTool.kt` | `Tools/Text/FindReplace.swift` | `Screens/Text/FindReplaceToolView.swift` | `NewTextToolsTest.kt` | `TextToolsTests.testFindReplaceLiteralRegexAndErrors` |
| 42 | `list-compare` | `tools/text/.../ListCompareTool.kt` | `Tools/Text/ListCompare.swift` | `Screens/Text/ListCompareToolView.swift` | `NewTextToolsTest.kt` | `TextToolsTests.testListCompareSets` |
| 43 | `string-escape` | `tools/text/.../StringEscapeTool.kt` | `Tools/Text/StringEscape.swift` | `Screens/Text/StringEscapeToolView.swift` | `NewTextToolsTest.kt` | `TextToolsTests.testStringEscapeAndUnescapeAllFormats` |
| 44 | `text-stats` | `tools/text/.../TextStatsTool.kt` | `Tools/Text/TextStats.swift` | `Screens/Text/TextStatsToolView.swift` | `NewTextToolsTest.kt` | `TextToolsTests.testTextStatsCounts` |
| 45 | `unicode-inspector` | `tools/text/.../UnicodeInspectorTool.kt` | `Tools/Text/UnicodeInspector.swift` | `Screens/Text/UnicodeInspectorToolView.swift` | `NewTextToolsTest.kt` | `TextToolsTests.testUnicodeInspectorDetectsInvisibleMixedScriptsAndNormalizes` |
| 46 | `http-status` | `tools/reference/.../HttpStatusTool.kt`, `HttpReferenceData.kt` | `Tools/Reference/HttpReference.swift` | `Screens/Network/HttpStatusToolView.swift` | `ReferenceLogicTest.kt` | `ReferenceToolsTests.testHttpStatusMethodsHeaders` |
| 47 | `chmod` | `tools/developer/.../ChmodCalculatorTool.kt` | `Tools/Developer/ChmodCalculator.swift` | `Screens/Network/ChmodCalculatorToolView.swift` | `NetToolsTest.kt` | `DeveloperToolsTests.testChmodOctalSymbolicAndExpressions` |
| 48 | `cidr` | `tools/developer/.../CidrCalculatorTool.kt`, `IpMath.kt` | `Tools/Developer/IpMath.swift` | `Screens/Network/CidrCalculatorToolView.swift` | `CidrIpv6Test.kt`, `NetToolsTest.kt` | `DeveloperToolsTests.testIpParsingFormattingAndCidrCalculations` |
| 49 | `ip-converter` | `tools/developer/.../IpConverterTool.kt`, `IpMath.kt` | `Tools/Developer/IpMath.swift` | `Screens/Network/IpConverterToolView.swift` | `NetToolsTest.kt` | `DeveloperToolsTests.testIpParsingFormattingAndCidrCalculations` |
| 50 | `mac` | `tools/developer/.../MacAddressTool.kt` | `Tools/Developer/MacAddressEngine.swift` | `Screens/Network/MacAddressToolView.swift` | `NetToolsTest.kt` | `DeveloperToolsTests.testMacAddressParsingVendorAndEui64` |
| 51 | `mime-types` | `tools/reference/.../MimeTypeTool.kt` | `Tools/Reference/MimeTypes.swift` | `Screens/Network/MimeTypeToolView.swift` | `ReferenceLogicTest.kt` | `ReferenceToolsTests.testMimeLookupAndMagicBytes` |
| 52 | `port-reference` | `tools/reference/.../PortReferenceTool.kt` | `Tools/Reference/PortReference.swift` | `Screens/Network/PortReferenceToolView.swift` | `ReferenceLogicTest.kt` | `ReferenceToolsTests.testPortFilterAndRandomFreePort` |
| 53 | `device-info` | `tools/reference/.../DeviceInfoTool.kt` | `Tools/Reference/DeviceInfo.swift` | `Screens/Network/DeviceInfoToolView.swift` | `ReferenceLogicTest.kt` | `ReferenceToolsTests.testDeviceInfoHelpers` |
| 54 | `cheatsheet` | `tools/reference/.../CheatsheetTool.kt`, `CheatsheetData.kt` | `Tools/Reference/CheatsheetEngine.swift`, `CheatsheetData.swift` | `Screens/Network/CheatsheetToolView.swift` | `ReferenceLogicTest.kt` | `ReferenceToolsTests.testCheatsheetsPlaceholdersAndSearch` |
| 55 | `color-picker` | `tools/developer/.../ColorPickerTool.kt`, `ColorMath.kt` | `Tools/Developer/ColorMath.swift` | `Screens/Graphics/ColorPickerToolView.swift` | `ColorMathTest.kt` | `DeveloperToolsTests.testColorParsingFormatsContrastAndPalette` |
| 56 | `contrast-checker` | `tools/developer/.../ContrastCheckerTool.kt`, `ColorMath.kt` | `Tools/Developer/ColorMath.swift` | `Screens/Graphics/ContrastCheckerToolView.swift` | `ColorMathTest.kt` | `DeveloperToolsTests.testColorParsingFormatsContrastAndPalette` |
| 57 | `color-palette` | `tools/developer/.../ColorPaletteTool.kt`, `ColorMath.kt` | `Tools/Developer/ColorMath.swift` | `Screens/Graphics/ColorPaletteToolView.swift` | `ColorMathTest.kt` | `DeveloperToolsTests.testColorParsingFormatsContrastAndPalette` |

## 2. Core Application Infrastructure Parity

| Upstream Component | Swift Counterpart | Notes |
|---|---|---|
| `Tool.kt`, `ToolDescriptor.kt`, `ToolCategory.kt`, `ToolRegistry.kt` | `Base/ToolModels.swift`, `Registry/DefaultToolRegistry.swift` | 8 categories, 57 tools, SF Symbols recorded on descriptors |
| `SharedContent.kt`, `FileCandidates` | `Base/SharedContent.swift` | Text, image, file URL routing and SVG markup/image routing |
| `SearchRank.kt` | `Base/SearchEngine.swift` | Multi-word ranking: title prefix, word start, substring, keyword/description |
| `LongTextStore.kt` | `Base/LongTextStore.swift` | In-memory + atomic temp-file spillover, 24-hour leftover sweep |
| `AccentPresets`, `Theme` (`core/designsystem`) | `Base/DevToysTheme.swift` | 11 accent presets, Light/Dark, AMOLED pure black, High Contrast, WCAG 4.5/7.0 adjustment |
| Settings & Favorites/Recents repository | `Base/SettingsRepository.swift` | UserDefaults persistence, max 6 recents |
| `LegalTexts` | `Base/LegalTexts.swift`, `LegalViews.swift` | License, Apache-2.0 notice, privacy policy, OSS licenses |
| `AppModule.kt` navigation shell | `DevToysApp.swift`, `AppState.swift`, `MainTabView.swift`, `ToolsListView.swift`, `FavoritesListView.swift`, `SettingsView.swift` | 3-tab shell: Tools, Favorites, Settings |

## 3. Platform-Specific Native iOS Implementations

- **Cryptography:** `CryptoKit` (MD5, SHA-1/224/256/384/512, AES-GCM, HMAC) and `CommonCrypto` (PBKDF2-HMAC-SHA256, AES-CBC PKCS#7), plus `Security` (`SecKeyCreateRandomKey` for RSA 2048/3072/4096 and EC P-256/P-384/P-521).
- **Compression:** System `zlib` (`libz.tbd`) for raw Deflate, Zlib, and GZip formats.
- **Barcodes:** `CoreImage` (`CIQRCodeGenerator`, `CIAztecCodeGenerator`, `CIPDF417BarcodeGenerator`) + pure-Swift encoders for Code 128, Code 39, Code 93, EAN-13, EAN-8, UPC-A, UPC-E, ITF, Codabar, and ECC 200 Data Matrix; on-device detection via Apple `Vision` (`VNDetectBarcodesRequest`).

## 4. Verification Summary

- `tidy.py` verifies SPDX headers (`AGPL-3.0-only`), zero Cyrillic characters, zero stubs/TODOs/FIXMEs, and Swift source LOC parity.
- GitHub Actions macOS CI (`macos-15`) builds, runs all unit tests (`DevToysTests`) and UI tests (`DevToysUITests`), reports `xccov` coverage, and produces a verified arm64 unsigned `.ipa` artifact.
