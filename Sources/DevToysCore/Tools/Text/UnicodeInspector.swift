// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct CodePointInfo: Equatable, Sendable {
    public let glyph: String
    public let hex: String
    public let name: String
    public let category: String
    public let block: String
    public let utf8: String
    public let utf16: String
    public let escapes: String
    public let suspicious: Bool

    public init(
        glyph: String,
        hex: String,
        name: String,
        category: String,
        block: String,
        utf8: String,
        utf16: String,
        escapes: String,
        suspicious: Bool
    ) {
        self.glyph = glyph
        self.hex = hex
        self.name = name
        self.category = category
        self.block = block
        self.utf8 = utf8
        self.utf16 = utf16
        self.escapes = escapes
        self.suspicious = suspicious
    }
}

public struct UnicodeInspection: Equatable, Sendable {
    public let codePoints: [UInt32]
    public let suspicious: [Bool]
    public let scripts: [String]
    public let mixedScripts: [String]

    public var suspiciousCount: Int { suspicious.filter { $0 }.count }

    public static let empty = UnicodeInspection(codePoints: [], suspicious: [], scripts: [], mixedScripts: [])
}

private let controlNames: [String] = [
    "NUL", "SOH", "STX", "ETX", "EOT", "ENQ", "ACK", "BEL",
    "BS", "HT", "LF", "VT", "FF", "CR", "SO", "SI",
    "DLE", "DC1", "DC2", "DC3", "DC4", "NAK", "SYN", "ETB",
    "CAN", "EM", "SUB", "ESC", "FS", "GS", "RS", "US"
]

public func asciiName(_ cp: Int) -> String {
    if cp < 32 { return controlNames[max(0, cp)] }
    if cp == 32 { return "SP" }
    if cp == 127 { return "DEL" }
    return String(UnicodeScalar(UInt8(cp)))
}

public func asciiRow(_ cp: Int) -> String {
    let dec = String(cp)
    let hex = String(cp, radix: 16, uppercase: true)
    let oct = String(cp, radix: 8)
    let bin = String(cp, radix: 2)
    let padDec = String(repeating: " ", count: max(0, 3 - dec.count))
    let padHex = String(repeating: "0", count: max(0, 2 - hex.count))
    let padOct = String(repeating: "0", count: max(0, 3 - oct.count))
    let padBin = String(repeating: "0", count: max(0, 7 - bin.count))
    return "\(padDec)\(dec)  \(padHex)\(hex)   \(padOct)\(oct)  \(padBin)\(bin)  \(asciiName(cp))"
}

private let invisibleLetters: Set<UInt32> = [0x034F, 0x115F, 0x1160, 0x17B4, 0x17B5, 0x2800, 0x3164, 0xFFA0]

private func isVariationSelector(_ cp: UInt32) -> Bool {
    (cp >= 0xFE00 && cp <= 0xFE0F) || (cp >= 0xE0100 && cp <= 0xE01EF) || (cp >= 0x180B && cp <= 0x180D) || cp == 0x180F
}

private func generalCategory(_ cp: UInt32) -> Unicode.GeneralCategory? {
    UnicodeScalar(cp)?.properties.generalCategory
}

public func isInvisibleOrBidi(_ cp: UInt32) -> Bool {
    guard let cat = generalCategory(cp) else { return false }
    switch cat {
    case .format, .lineSeparator, .paragraphSeparator:
        return true
    case .spaceSeparator:
        return cp != 0x20
    case .control:
        return cp != 0x09 && cp != 0x0A && cp != 0x0D
    default:
        return invisibleLetters.contains(cp) || isVariationSelector(cp)
    }
}

private let joinerScripts: Set<String> = [
    "Arabic", "Syriac", "Mongolian", "Devanagari", "Bengali", "Gurmukhi",
    "Gujarati", "Oriya", "Tamil", "Telugu", "Kannada", "Malayalam",
    "Sinhala", "Khmer", "Myanmar"
]

private func isMark(_ cp: UInt32) -> Bool {
    guard let cat = generalCategory(cp) else { return false }
    return cat == .nonspacingMark || cat == .spacingMark || cat == .enclosingMark
}

private func isSymbol(_ cp: UInt32) -> Bool {
    guard let cat = generalCategory(cp) else { return false }
    return cat == .otherSymbol || cat == .mathSymbol
}

private func isEmoji(_ cp: UInt32) -> Bool {
    (cp >= 0x1F000 && cp <= 0x1FAFF) || ((cp >= 0x2190 && cp <= 0x2BFF) && isSymbol(cp))
}

private let otherEmojiBases: Set<UInt32> = [0x23, 0x2A, 0x203C, 0x2049, 0x2139, 0x3030]

private func isIdeographic(_ cp: UInt32) -> Bool {
    guard let sc = UnicodeScalar(cp) else { return false }
    if sc.properties.isIdeographic { return true }
    return (cp >= 0x4E00 && cp <= 0x9FFF) || (cp >= 0x3400 && cp <= 0x4DBF) ||
           (cp >= 0x20000 && cp <= 0x2A6DF) || (cp >= 0x3040 && cp <= 0x30FF) ||
           (cp >= 0xAC00 && cp <= 0xD7AF) || (cp >= 0xF900 && cp <= 0xFAFF)
}

public func unicodeScriptName(_ cp: UInt32) -> String {
    if cp <= 0x0040 { return "Common" }
    if cp >= 0x0041 && cp <= 0x005A { return "Latin" }
    if cp >= 0x0061 && cp <= 0x007A { return "Latin" }
    if cp <= 0x00BF { return "Common" }
    if cp >= 0x00C0 && cp <= 0x024F { return "Latin" }
    if cp >= 0x0300 && cp <= 0x036F { return "Inherited" }
    if cp >= 0x0370 && cp <= 0x03FF { return "Greek" }
    if cp >= 0x0400 && cp <= 0x052F { return "Cyrillic" }
    if cp >= 0x0530 && cp <= 0x058F { return "Armenian" }
    if cp >= 0x0590 && cp <= 0x05FF { return "Hebrew" }
    if cp >= 0x0600 && cp <= 0x06FF { return "Arabic" }
    if cp >= 0x0700 && cp <= 0x074F { return "Syriac" }
    if cp >= 0x0900 && cp <= 0x097F { return "Devanagari" }
    if cp >= 0x0980 && cp <= 0x09FF { return "Bengali" }
    if cp >= 0x0A00 && cp <= 0x0A7F { return "Gurmukhi" }
    if cp >= 0x0A80 && cp <= 0x0AFF { return "Gujarati" }
    if cp >= 0x0B00 && cp <= 0x0B7F { return "Oriya" }
    if cp >= 0x0B80 && cp <= 0x0BFF { return "Tamil" }
    if cp >= 0x0C00 && cp <= 0x0C7F { return "Telugu" }
    if cp >= 0x0C80 && cp <= 0x0CFF { return "Kannada" }
    if cp >= 0x0D00 && cp <= 0x0D7F { return "Malayalam" }
    if cp >= 0x0D80 && cp <= 0x0DFF { return "Sinhala" }
    if cp >= 0x0E00 && cp <= 0x0E7F { return "Thai" }
    if cp >= 0x0E80 && cp <= 0x0EFF { return "Lao" }
    if cp >= 0x1000 && cp <= 0x109F { return "Myanmar" }
    if cp >= 0x1780 && cp <= 0x17FF { return "Khmer" }
    if cp >= 0x1800 && cp <= 0x18AF { return "Mongolian" }
    if cp >= 0x1E00 && cp <= 0x1EFF { return "Latin" }
    if cp >= 0x2E80 && cp <= 0x2FFF { return "Common" }
    if cp >= 0x3000 && cp <= 0x303F { return "Common" }
    if cp >= 0x3040 && cp <= 0x309F { return "Hiragana" }
    if cp >= 0x30A0 && cp <= 0x30FF { return "Katakana" }
    if cp >= 0x3100 && cp <= 0x312F { return "Bopomofo" }
    if cp >= 0x3130 && cp <= 0x318F { return "Hangul" }
    if cp >= 0x3400 && cp <= 0x4DBF { return "Han" }
    if cp >= 0x4E00 && cp <= 0x9FFF { return "Han" }
    if cp >= 0xAC00 && cp <= 0xD7AF { return "Hangul" }
    if cp >= 0xFF00 && cp <= 0xFFEF { return "Common" }
    if cp >= 0x1F300 && cp <= 0x1FAFF { return "Common" }
    return "Common"
}

private func isLetterCP(_ cp: UInt32) -> Bool {
    guard let cat = generalCategory(cp) else { return false }
    return cat.rawValue.first == "L"
}

private func isDigitCP(_ cp: UInt32) -> Bool {
    generalCategory(cp) == .decimalNumber
}

private func isMongolianLetter(_ cp: UInt32) -> Bool {
    isLetterCP(cp) && unicodeScriptName(cp) == "Mongolian"
}

private func takesSelector(base: UInt32, vs: UInt32) -> Bool {
    if vs >= 0xE0100 && vs <= 0xE01EF { return isIdeographic(base) }
    if vs >= 0x180B && vs <= 0x180F { return isMongolianLetter(base) }
    return isEmoji(base) || isSymbol(base) || isDigitCP(base) || isIdeographic(base) || otherEmojiBases.contains(base)
}

private let blackFlag: UInt32 = 0x1F3F4
private let cancelTag: UInt32 = 0xE007F

private func regionTags(_ cps: [UInt32], flag: Int) -> Int {
    var end = flag + 1
    while end < cps.count && ((cps[end] >= 0xE0030 && cps[end] <= 0xE0039) || (cps[end] >= 0xE0061 && cps[end] <= 0xE007A)) {
        end += 1
    }
    let letters = end - flag - 1
    return (letters >= 3 && letters <= 6 && end < cps.count && cps[end] == cancelTag) ? letters + 1 : 0
}

private func isNeededJoiner(_ cps: [UInt32], _ i: Int) -> Bool {
    guard i + 1 < cps.count else { return false }
    let next = cps[i + 1]
    var p = i - 1
    if cps[i] == 0x200D && isEmoji(next) {
        if p >= 0 && cps[p] == 0xFE0F { p -= 1 }
        return p >= 0 && (isEmoji(cps[p]) || cps[p] == cancelTag)
    }
    while p >= 0 && isMark(cps[p]) && unicodeScriptName(cps[p]) == "Inherited" { p -= 1 }
    func joins(_ cp: UInt32) -> Bool {
        (isLetterCP(cp) || isMark(cp)) && joinerScripts.contains(unicodeScriptName(cp))
    }
    return p >= 0 && joins(cps[p]) && joins(next)
}

private func isNeededVowelSeparator(_ cps: [UInt32], _ i: Int) -> Bool {
    let before = (i > 1 && isVariationSelector(cps[i - 1])) ? i - 2 : i - 1
    return before >= 0 && i + 1 < cps.count && isMongolianLetter(cps[before]) && isMongolianLetter(cps[i + 1])
}

private func isInBraille(_ cps: [UInt32], _ i: Int) -> Bool {
    var before = i
    while before >= 0 && cps[before] == 0x2800 { before -= 1 }
    var after = i
    while after < cps.count && cps[after] == 0x2800 { after += 1 }
    let beforeOk = before >= 0 && cps[before] >= 0x2801 && cps[before] <= 0x28FF
    let afterOk = after < cps.count && cps[after] >= 0x2801 && cps[after] <= 0x28FF
    return beforeOk || afterOk
}

public func suspiciousFlags(_ cps: [UInt32]) -> [Bool] {
    var flags = Array(repeating: false, count: cps.count)
    var i = 0
    while i < cps.count {
        let cp = cps[i]
        let needed: Bool
        if cp == 0x200C || cp == 0x200D {
            needed = isNeededJoiner(cps, i)
        } else if cp == 0x180E {
            needed = isNeededVowelSeparator(cps, i)
        } else if cp == 0x2800 {
            needed = isInBraille(cps, i)
        } else if isVariationSelector(cp) {
            needed = i > 0 && takesSelector(base: cps[i - 1], vs: cp)
        } else {
            needed = false
        }
        flags[i] = isInvisibleOrBidi(cp) && !needed
        i += (cp == blackFlag) ? (1 + regionTags(cps, i)) : 1
    }
    return flags
}

public func removeInvisible(_ s: String) -> String {
    let cps = s.unicodeScalars.map { $0.value }
    let flags = suspiciousFlags(cps)
    var out = ""
    for (i, cp) in cps.enumerated() {
        if !flags[i] {
            if let sc = UnicodeScalar(cp) { out.unicodeScalars.append(sc) }
        } else if generalCategory(cp) == .spaceSeparator {
            out.append(" ")
        }
    }
    return out
}

private func hexByte(_ b: UInt8) -> String {
    let s = String(b, radix: 16, uppercase: true)
    return String(repeating: "0", count: max(0, 2 - s.count)) + s
}

public func titleName(_ raw: String) -> String {
    let upperWords: Set<String> = ["CJK", "IPA"]
    return raw.split(separator: "_").map { part in
        let w = String(part)
        if upperWords.contains(w) { return w }
        if w == "AND" { return "and" }
        return w.lowercased().prefix(1).uppercased() + w.lowercased().dropFirst()
    }.joined(separator: " ")
}

private let combinedScripts: [Set<String>] = [
    ["Latin", "Han", "Hiragana", "Katakana"],
    ["Latin", "Han", "Hangul"],
    ["Latin", "Han", "Bopomofo"]
]

public func inspectUnicode(_ s: String) -> UnicodeInspection {
    let cps = s.unicodeScalars.map { $0.value }
    var all: [String] = []
    var allSet = Set<String>()
    var word: [String] = []
    var wordSet = Set<String>()
    var mixed: [String] = []

    func endWord() {
        if mixed.isEmpty && wordSet.count > 1 && !combinedScripts.contains(where: { $0.isSuperset(of: wordSet) }) {
            mixed = word
        }
        word = []
        wordSet = []
    }

    for cp in cps {
        if isLetterCP(cp) {
            let script = unicodeScriptName(cp)
            if script != "Common" && script != "Inherited" {
                if allSet.insert(script).inserted { all.append(script) }
                if wordSet.insert(script).inserted { word.append(script) }
            }
        } else if !isDigitCP(cp) && !isMark(cp) && generalCategory(cp) != .format {
            endWord()
        }
    }
    endWord()
    return UnicodeInspection(
        codePoints: cps,
        suspicious: suspiciousFlags(cps),
        scripts: all.map(titleName),
        mixedScripts: mixed.map(titleName)
    )
}

private func unicodeBlockName(_ cp: UInt32) -> String {
    let blocks: [(UInt32, UInt32, String)] = [
        (0x0000, 0x007F, "BASIC_LATIN"),
        (0x0080, 0x00FF, "LATIN_1_SUPPLEMENT"),
        (0x0100, 0x017F, "LATIN_EXTENDED_A"),
        (0x0180, 0x024F, "LATIN_EXTENDED_B"),
        (0x0250, 0x02AF, "IPA_EXTENSIONS"),
        (0x02B0, 0x02FF, "SPACING_MODIFIER_LETTERS"),
        (0x0300, 0x036F, "COMBINING_DIACRITICAL_MARKS"),
        (0x0370, 0x03FF, "GREEK_AND_COPTIC"),
        (0x0400, 0x04FF, "CYRILLIC"),
        (0x0530, 0x058F, "ARMENIAN"),
        (0x0590, 0x05FF, "HEBREW"),
        (0x0600, 0x06FF, "ARABIC"),
        (0x0900, 0x097F, "DEVANAGARI"),
        (0x0E00, 0x0E7F, "THAI"),
        (0x2000, 0x206F, "GENERAL_PUNCTUATION"),
        (0x2070, 0x209F, "SUPERSCRIPTS_AND_SUBSCRIPTS"),
        (0x20A0, 0x20CF, "CURRENCY_SYMBOLS"),
        (0x2100, 0x214F, "LETTERLIKE_SYMBOLS"),
        (0x2150, 0x218F, "NUMBER_FORMS"),
        (0x2190, 0x21FF, "ARROWS"),
        (0x2200, 0x22FF, "MATHEMATICAL_OPERATORS"),
        (0x2300, 0x23FF, "MISCELLANEOUS_TECHNICAL"),
        (0x2400, 0x243F, "CONTROL_PICTURES"),
        (0x2500, 0x257F, "BOX_DRAWING"),
        (0x2580, 0x259F, "BLOCK_ELEMENTS"),
        (0x25A0, 0x25FF, "GEOMETRIC_SHAPES"),
        (0x2600, 0x26FF, "MISCELLANEOUS_SYMBOLS"),
        (0x2700, 0x27BF, "DINGBATS"),
        (0x2800, 0x28FF, "BRAILLE_PATTERNS"),
        (0x3000, 0x303F, "CJK_SYMBOLS_AND_PUNCTUATION"),
        (0x3040, 0x309F, "HIRAGANA"),
        (0x30A0, 0x30FF, "KATAKANA"),
        (0x4E00, 0x9FFF, "CJK_UNIFIED_IDEOGRAPHS"),
        (0xAC00, 0xD7AF, "HANGUL_SYLLABLES"),
        (0xFE00, 0xFE0F, "VARIATION_SELECTORS"),
        (0xFF00, 0xFFEF, "HALFWIDTH_AND_FULLWIDTH_FORMS"),
        (0x1F300, 0x1F5FF, "MISCELLANEOUS_SYMBOLS_AND_PICTOGRAPHS"),
        (0x1F600, 0x1F64F, "EMOTICONS"),
        (0x1F680, 0x1F6FF, "TRANSPORT_AND_MAP_SYMBOLS"),
        (0x1F900, 0x1F9FF, "SUPPLEMENTAL_SYMBOLS_AND_PICTOGRAPHS")
    ]
    for (start, end, name) in blocks where cp >= start && cp <= end {
        return titleName(name)
    }
    if cp > 0xFFFF { return "Supplementary Private Use Area / Any Plane" }
    return "No block"
}

public func codePointInfo(_ cp: UInt32, suspicious: Bool? = nil) -> CodePointInfo {
    let isSusp = suspicious ?? isInvisibleOrBidi(cp)
    let cat = generalCategory(cp)
    let catCode = cat.map { generalCategoryCode($0) } ?? "Cn"
    let catName = cat.map { constantCategoryName($0) } ?? "Unknown"
    let scalarStr: String
    if let sc = UnicodeScalar(cp) {
        scalarStr = String(sc)
    } else {
        scalarStr = "\u{FFFD}"
    }
    let utf8Bytes = Array(scalarStr.utf8)
    let hex = String(cp, radix: 16, uppercase: true)
    let paddedHex = String(repeating: "0", count: max(0, 4 - hex.count)) + hex

    let glyph: String
    if cat == .control && cp < 0x20 {
        glyph = UnicodeScalar(0x2400 + cp).map(String.init) ?? scalarStr
    } else if isSusp {
        glyph = "\u{00B7}"
    } else if cat == .nonspacingMark || cat == .enclosingMark {
        glyph = "\u{25CC}" + scalarStr
    } else {
        glyph = scalarStr
    }

    let name: String
    if let scalar = UnicodeScalar(cp) {
        let n = scalar.properties.name
        name = n.isEmpty ? "Unassigned" : n
    } else {
        name = "Unassigned"
    }

    let utf8Str = utf8Bytes.map(hexByte).joined(separator: " ")
    let utf16Str = scalarStr.utf16.map { unit in
        let h = String(unit, radix: 16, uppercase: true)
        return String(repeating: "0", count: max(0, 4 - h.count)) + h
    }.joined(separator: " ")
    let unescapedScalars = scalarStr.utf16.map { unit in
        let h = String(unit, radix: 16, uppercase: true)
        return "\\u" + String(repeating: "0", count: max(0, 4 - h.count)) + h
    }.joined()
    let escapes = "\(unescapedScalars) \u{00B7} \\u{\(paddedHex)} \u{00B7} &#x\(paddedHex); \u{00B7} " + utf8Bytes.map { "%" + hexByte($0) }.joined()

    return CodePointInfo(
        glyph: glyph,
        hex: "U+\(paddedHex)",
        name: name,
        category: "\(catCode) \(catName)",
        block: unicodeBlockName(cp),
        utf8: utf8Str,
        utf16: utf16Str,
        escapes: escapes,
        suspicious: isSusp
    )
}

private func generalCategoryCode(_ cat: Unicode.GeneralCategory) -> String {
    switch cat {
    case .uppercaseLetter: return "Lu"
    case .lowercaseLetter: return "Ll"
    case .titlecaseLetter: return "Lt"
    case .modifierLetter: return "Lm"
    case .otherLetter: return "Lo"
    case .nonspacingMark: return "Mn"
    case .spacingMark: return "Mc"
    case .enclosingMark: return "Me"
    case .decimalNumber: return "Nd"
    case .letterNumber: return "Nl"
    case .otherNumber: return "No"
    case .connectorPunctuation: return "Pc"
    case .dashPunctuation: return "Pd"
    case .openPunctuation: return "Ps"
    case .closePunctuation: return "Pe"
    case .initialPunctuation: return "Pi"
    case .finalPunctuation: return "Pf"
    case .otherPunctuation: return "Po"
    case .mathSymbol: return "Sm"
    case .currencySymbol: return "Sc"
    case .modifierSymbol: return "Sk"
    case .otherSymbol: return "So"
    case .spaceSeparator: return "Zs"
    case .lineSeparator: return "Zl"
    case .paragraphSeparator: return "Zp"
    case .control: return "Cc"
    case .format: return "Cf"
    case .surrogate: return "Cs"
    case .privateUse: return "Co"
    case .unassigned: return "Cn"
    @unknown default: return "Cn"
    }
}

private func constantCategoryName(_ cat: Unicode.GeneralCategory) -> String {
    switch cat {
    case .uppercaseLetter: return "Uppercase letter"
    case .lowercaseLetter: return "Lowercase letter"
    case .titlecaseLetter: return "Titlecase letter"
    case .modifierLetter: return "Modifier letter"
    case .otherLetter: return "Other letter"
    case .nonspacingMark: return "Nonspacing mark"
    case .spacingMark: return "Spacing mark"
    case .enclosingMark: return "Enclosing mark"
    case .decimalNumber: return "Decimal number"
    case .letterNumber: return "Letter number"
    case .otherNumber: return "Other number"
    case .connectorPunctuation: return "Connector punctuation"
    case .dashPunctuation: return "Dash punctuation"
    case .openPunctuation: return "Open punctuation"
    case .closePunctuation: return "Close punctuation"
    case .initialPunctuation: return "Initial punctuation"
    case .finalPunctuation: return "Final punctuation"
    case .otherPunctuation: return "Other punctuation"
    case .mathSymbol: return "Math symbol"
    case .currencySymbol: return "Currency symbol"
    case .modifierSymbol: return "Modifier symbol"
    case .otherSymbol: return "Other symbol"
    case .spaceSeparator: return "Space separator"
    case .lineSeparator: return "Line separator"
    case .paragraphSeparator: return "Paragraph separator"
    case .control: return "Control"
    case .format: return "Format"
    case .surrogate: return "Surrogate"
    case .privateUse: return "Private use"
    case .unassigned: return "Unassigned"
    @unknown default: return "Unknown"
    }
}

public func normalizationRows(_ s: String) -> [(String, String)] {
    let forms: [(String, String)] = [
        ("NFC", s.precomposedStringWithCanonicalMapping),
        ("NFD", s.decomposedStringWithCanonicalMapping),
        ("NFKC", s.precomposedStringWithCompatibilityMapping),
        ("NFKD", s.decomposedStringWithCompatibilityMapping)
    ]
    return forms.map { (name, out) in
        let cps = out.unicodeScalars.count
        let same = out == s ? "same as input" : "differs from input"
        return ("\(name), \(cps) code points, \(same)", out)
    }
}

public final class UnicodeInspectorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "unicode-inspector",
        title: "Unicode Inspector",
        description: "Inspect code points and find hidden characters",
        sfSymbol: "character.book.closed",
        category: .text,
        keywords: ["unicode", "ascii", "table", "code point", "invisible", "zero width", "bidi", "homoglyph", "normalize", "nfc", "utf-8", "character"],
        accepts: [.text]
    )
    public init() {}
}
