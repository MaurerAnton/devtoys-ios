// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Returns UTF-8 string if bytes are valid UTF-8 without ISO control characters (except tab, LF, CR), otherwise nil.
public func utf8OrNull(_ bytes: [UInt8]) -> String? {
    let data = Data(bytes)
    guard let text = String(data: data, encoding: .utf8) else { return nil }
    // Ensure lossless round-trip (reject non-shortest forms / lone surrogates)
    guard Array(text.utf8) == bytes else { return nil }
    for scalar in text.unicodeScalars {
        let v = scalar.value
        if v < 0x20 && v != 0x09 && v != 0x0A && v != 0x0D { return nil }
        if v == 0x7F { return nil }
    }
    return text
}

public func isMeaningful(_ bytes: [UInt8]) -> Bool {
    !bytes.isEmpty && (utf8OrNull(bytes) != nil || detectFileType(bytes) != nil)
}

private let hexLowerDigits = Array("0123456789abcdef")
private let hexUpperDigits = Array("0123456789ABCDEF")

public func hexString(_ bytes: [UInt8], upper: Bool = false, separator: String = "", prefix: String = "") -> String {
    if bytes.isEmpty { return "" }
    let digits = upper ? hexUpperDigits : hexLowerDigits
    var out = ""
    out.reserveCapacity(bytes.count * (2 + separator.count + prefix.count))
    for i in 0..<bytes.count {
        if i > 0 { out += separator }
        if !prefix.isEmpty { out += prefix }
        let b = Int(bytes[i])
        out.append(digits[(b >> 4) & 0xF])
        out.append(digits[b & 0xF])
    }
    return out
}

public func hexDump(_ bytes: [UInt8], upper: Bool = false) -> String {
    let digits = upper ? hexUpperDigits : hexLowerDigits
    var lines: [String] = []
    var offset = 0
    while offset < bytes.count {
        let end = min(offset + 16, bytes.count)
        let row = bytes[offset..<end]
        var line = String(format: "%08x  ", offset)
        for i in 0..<16 {
            if i < row.count {
                let b = Int(row[row.startIndex + i])
                line.append(digits[(b >> 4) & 0xF])
                line.append(digits[b & 0xF])
                line.append(" ")
            } else {
                line += "   "
            }
            if i == 7 { line.append(" ") }
        }
        line.append(" |")
        for b in row {
            if b >= 0x20 && b <= 0x7E {
                line.append(Character(UnicodeScalar(b)))
            } else {
                line.append(".")
            }
        }
        line.append("|")
        lines.append(line)
        offset += 16
    }
    return lines.joined(separator: "\n")
}

public func detectFileType(_ b: [UInt8]) -> (label: String, ext: String)? {
    func starts(_ sig: [UInt8]) -> Bool {
        b.count >= sig.count && sig.enumerated().allSatisfy { b[$0.offset] == $0.element }
    }
    if starts([0x89, 0x50, 0x4E, 0x47]) { return ("PNG image", "png") }
    if starts([0xFF, 0xD8, 0xFF]) { return ("JPEG image", "jpg") }
    if starts([0x47, 0x49, 0x46, 0x38]) { return ("GIF image", "gif") }
    if starts([0x52, 0x49, 0x46, 0x46]) && b.count >= 12 && Array(b[8..<12]) == Array("WEBP".utf8) {
        return ("WebP image", "webp")
    }
    if starts([0x25, 0x50, 0x44, 0x46]) { return ("PDF document", "pdf") }
    if starts([0x50, 0x4B, 0x03, 0x04]) { return ("ZIP archive", "zip") }
    if starts([0x1F, 0x8B]) { return ("GZip data", "gz") }
    if starts([0x30, 0x82]) { return ("DER (ASN.1) data", "der") }
    if starts([0x7F, 0x45, 0x4C, 0x46]) { return ("ELF binary", "elf") }
    return nil
}

public func formatSize(_ n: Int) -> String {
    if n < 1024 { return "\(n) B" }
    if n < 1024 * 1024 { return String(format: "%.1f KB", Double(n) / 1024.0) }
    return String(format: "%.1f MB", Double(n) / (1024.0 * 1024.0))
}

public func hexDigitValue(_ c: Character) -> UInt8? {
    guard let s = c.unicodeScalars.first, c.unicodeScalars.count == 1 else { return nil }
    let v = s.value
    if v >= 48 && v <= 57 { return UInt8(v - 48) }
    if v >= 97 && v <= 102 { return UInt8(v - 87) }
    if v >= 65 && v <= 70 { return UInt8(v - 55) }
    return nil
}

public func isHexDigit(_ c: Character) -> Bool {
    hexDigitValue(c) != nil
}
