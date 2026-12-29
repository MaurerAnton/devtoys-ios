// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public func rotN(_ input: String, shift: Int) -> String {
    let s = ((shift % 26) + 26) % 26
    var out = ""
    out.reserveCapacity(input.count)
    for scalar in input.unicodeScalars {
        let v = scalar.value
        if v >= 97 && v <= 122 {
            let shifted = (v - 97 + UInt32(s)) % 26 + 97
            out.unicodeScalars.append(UnicodeScalar(shifted)!)
        } else if v >= 65 && v <= 90 {
            let shifted = (v - 65 + UInt32(s)) % 26 + 65
            out.unicodeScalars.append(UnicodeScalar(shifted)!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

public func rot47(_ input: String) -> String {
    var out = ""
    for scalar in input.unicodeScalars {
        let v = scalar.value
        if v >= 33 && v <= 126 {
            let rotated = 33 + ((v - 33 + 47) % 94)
            out.unicodeScalars.append(UnicodeScalar(rotated)!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

public func rot18(_ input: String) -> String {
    let r = rotN(input, shift: 13)
    var out = ""
    for scalar in r.unicodeScalars {
        let v = scalar.value
        if v >= 48 && v <= 57 {
            let digit = 48 + ((v - 48 + 5) % 10)
            out.unicodeScalars.append(UnicodeScalar(digit)!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

public func atbash(_ input: String) -> String {
    var out = ""
    for scalar in input.unicodeScalars {
        let v = scalar.value
        if v >= 97 && v <= 122 {
            out.unicodeScalars.append(UnicodeScalar(122 - (v - 97))!)
        } else if v >= 65 && v <= 90 {
            out.unicodeScalars.append(UnicodeScalar(90 - (v - 65))!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

public func vigenere(_ input: String, key: String, decrypt: Bool) -> String? {
    let shifts = key.lowercased().unicodeScalars.compactMap { s -> Int? in
        (s.value >= 97 && s.value <= 122) ? Int(s.value - 97) : nil
    }
    if shifts.isEmpty { return nil }
    var i = 0
    var out = ""
    for scalar in input.unicodeScalars {
        let v = scalar.value
        if v >= 97 && v <= 122 {
            let s = shifts[i % shifts.count]
            i += 1
            let shift = decrypt ? (26 - s) : s
            out.unicodeScalars.append(UnicodeScalar((v - 97 + UInt32(shift)) % 26 + 97)!)
        } else if v >= 65 && v <= 90 {
            let s = shifts[i % shifts.count]
            i += 1
            let shift = decrypt ? (26 - s) : s
            out.unicodeScalars.append(UnicodeScalar((v - 65 + UInt32(shift)) % 26 + 65)!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

public func xorBytes(_ data: [UInt8], key: [UInt8]) -> [UInt8] {
    precondition(!key.isEmpty, "XOR key must not be empty")
    return data.enumerated().map { $0.element ^ key[$0.offset % key.count] }
}

private let englishFreq: [Double] = [
    8.2, 1.5, 2.8, 4.3, 12.7, 2.2, 2.0, 6.1, 7.0, 0.15, 0.77, 4.0, 2.4,
    6.7, 7.5, 1.9, 0.095, 6.0, 6.3, 9.1, 2.8, 0.98, 2.4, 0.15, 2.0, 0.074
]

private let commonBigrams: Set<String> = Set(
    ("th he in er an re on at en nd ti es or te of ed is it al ar st to nt ng se ha as ou io " +
     "le ve co me de hi ri ro ic ne ea ra ce li ch ll be ma si om ur").split(separator: " ").map(String.init)
)

private let commonWords: Set<String> = Set(
    ("the of and to in is you that it he was for on are as with his they at be this have from or " +
     "one had by but not what all were we when your can said there an each which she do how their " +
     "if will up other about out many then them these so some her would make like him into time has " +
     "look two more go see no way could people my than first been who its now day did get come made may i a am").split(separator: " ").map(String.init)
)

public func englishScore(_ text: String) -> Double {
    let words = text.lowercased().split(whereSeparator: { !$0.isASCII || !$0.isLetter }).map(String.init)
        .filter { !$0.isEmpty }
    let letters = words.reduce(0) { $0 + $1.count }
    if letters == 0 { return -Double.infinity }
    var counts = [Int](repeating: 0, count: 26)
    for w in words {
        for c in w.unicodeScalars where c.value >= 97 && c.value <= 122 {
            counts[Int(c.value - 97)] += 1
        }
    }
    var chi = 0.0
    for i in 0..<26 {
        let expected = Double(letters) * englishFreq[i] / 100.0
        let diff = Double(counts[i]) - expected
        chi += (diff * diff) / expected
    }
    let pairs = words.reduce(0) { $0 + max(0, $1.count - 1) }
    var bigramHits = 0
    for w in words {
        let chars = Array(w)
        if chars.count >= 2 {
            for i in 0..<(chars.count - 1) {
                if commonBigrams.contains(String(chars[i...i+1])) { bigramHits += 1 }
            }
        }
    }
    let wordLetters = words.filter { commonWords.contains($0) }.reduce(0) { $0 + $1.count }
    let bigramTerm = pairs > 0 ? Double(bigramHits) / Double(pairs) : 0.0
    return 2.0 * Double(wordLetters) / Double(letters) + bigramTerm + 1.0 / (1.0 + chi / Double(letters))
}

public func allShifts(_ input: String) -> [(Int, String)] {
    (1...25).map { ($0, rotN(input, shift: $0)) }
        .sorted { lhs, rhs in
            let a = englishScore(lhs.1)
            let b = englishScore(rhs.1)
            if a != b { return a > b }
            return lhs.0 < rhs.0
        }
}

public enum Cipher: String, CaseIterable, Sendable {
    case caesar = "CAESAR"
    case rot47 = "ROT47"
    case rot18 = "ROT18"
    case atbash = "ATBASH"
    case vigenere = "VIGENERE"
    case xor = "XOR"

    public var label: String {
        switch self {
        case .caesar: return "Caesar / ROT-N"
        case .rot47: return "ROT47"
        case .rot18: return "ROT18 (letters + digits)"
        case .atbash: return "Atbash"
        case .vigenere: return "Vigenère"
        case .xor: return "XOR (repeating key)"
        }
    }
}

public struct Rot13Tool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "rot13",
        title: "ROT13 / Classic Ciphers",
        description: "ROT13, Caesar, Vigenère, XOR and more",
        sfSymbol: "arrow.triangle.2.circlepath",
        category: .encodersDecoders,
        keywords: ["rot13", "cipher", "caesar", "rot47", "atbash", "vigenere", "xor", "ctf"]
    )
    public init() {}
}
