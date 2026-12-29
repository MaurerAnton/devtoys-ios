// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let chmodSetUid = 0x800
public let chmodSetGid = 0x400
public let chmodSticky = 0x200
public let chmodFileBase = 0x1B6 // 0666
public let chmodDirBase = 0x1FF // 0777

public func octalMode(_ mode: Int) -> String {
    if mode > chmodDirBase {
        return String(format: "%04o", mode)
    }
    return String(format: "%03o", mode)
}

public func chmodSymbolic(_ mode: Int) -> String {
    var out = ""
    for who in 0..<3 {
        let bits = (mode >> (6 - who * 3)) & 7
        out.append((bits & 4) != 0 ? "r" : "-")
        out.append((bits & 2) != 0 ? "w" : "-")
        let x = (bits & 1) != 0
        let special = (mode & (chmodSetUid >> who)) != 0
        if !special {
            out.append(x ? "x" : "-")
        } else if who == 2 {
            out.append(x ? "t" : "T")
        } else {
            out.append(x ? "s" : "S")
        }
    }
    return out
}

public func parseSymbolic(_ s: String) -> Int? {
    let chars = Array(s)
    if chars.count != 9 { return nil }
    var mode = 0
    for who in 0..<3 {
        let shift = 6 - who * 3
        let r = chars[who * 3]
        let w = chars[who * 3 + 1]
        let x = chars[who * 3 + 2]
        if r == "r" { mode |= 4 << shift }
        else if r != "-" { return nil }
        if w == "w" { mode |= 2 << shift }
        else if w != "-" { return nil }
        let sp: Character = who == 2 ? "t" : "s"
        let spUpper: Character = who == 2 ? "T" : "S"
        if x == "x" { mode |= 1 << shift }
        else if x == "-" { }
        else if x == sp { mode |= (1 << shift) | (chmodSetUid >> who) }
        else if x == spUpper { mode |= chmodSetUid >> who }
        else { return nil }
    }
    return mode
}

public func parseChmodLiteral(_ text: String) -> (mode: Int, fileType: Character?)? {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if (3...4).contains(t.count) && t.allSatisfy({ $0 >= "0" && $0 <= "7" }) {
        if let v = Int(t, radix: 8) { return (v, nil) }
    }
    if let sym = parseSymbolic(t) { return (sym, nil) }
    let trimmedMarkers = String(t.reversed().drop(while: { $0 == "@" || $0 == "+" || $0 == "." }).reversed())
    if trimmedMarkers.count == 10, let first = trimmedMarkers.first, "-dlcbps".contains(first) {
        let rest = String(trimmedMarkers.dropFirst())
        if let sym = parseSymbolic(rest) { return (sym, first) }
    }
    return nil
}

public func fileTypeName(_ c: String) -> String? {
    switch c {
    case "-": return "Regular file"
    case "d": return "Directory"
    case "l": return "Symbolic link"
    case "c": return "Character device"
    case "b": return "Block device"
    case "p": return "Named pipe"
    case "s": return "Socket"
    default: return nil
    }
}

public func applyChmodExpression(_ expr: String, start: Int, isDirectory: Bool = false) -> Int? {
    if expr.isEmpty { return nil }
    let whoBits: [(Int, Int)] = [(4, 6), (2, 3), (1, 0)]
    var mode = start
    for clause in expr.split(separator: ",", omittingEmptySubsequences: false) {
        let chars = Array(clause)
        var i = 0
        var who = 0
        while i < chars.count && "ugoa".contains(chars[i]) {
            switch chars[i] {
            case "u": who |= 4
            case "g": who |= 2
            case "o": who |= 1
            default: who |= 7
            }
            i += 1
        }
        if who == 0 { who = 7 }
        if i >= chars.count { return nil }
        while i < chars.count {
            let op = chars[i]; i += 1
            if op != "+" && op != "-" && op != "=" { return nil }
            var perm = 0
            var special = 0
            if i < chars.count && "ugo".contains(chars[i]) {
                let shift: Int
                switch chars[i] {
                case "u": shift = 6
                case "g": shift = 3
                default: shift = 0
                }
                perm = (mode >> shift) & 7
                i += 1
            } else {
                while i < chars.count && "rwxXst".contains(chars[i]) {
                    switch chars[i] {
                    case "r": perm |= 4
                    case "w": perm |= 2
                    case "x": perm |= 1
                    case "X": if isDirectory || (mode & 0b001_001_001) != 0 { perm |= 1 }
                    case "s":
                        if (who & 4) != 0 { special |= chmodSetUid }
                        if (who & 2) != 0 { special |= chmodSetGid }
                    case "t": if (who & 1) != 0 { special |= chmodSticky }
                    default: break
                    }
                    i += 1
                }
            }
            var bits = special
            var clear = 0
            for (w, shift) in whoBits where (who & w) != 0 {
                bits |= (perm << shift)
                clear |= (7 << shift) | (chmodSetUid >> (2 - shift / 3))
            }
            switch op {
            case "+": mode |= bits
            case "-": mode &= ~bits
            default: mode = (mode & ~clear) | bits
            }
        }
    }
    return mode & 0xFFF
}

public struct ChmodCalculatorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "chmod",
        title: "Chmod Calculator",
        description: "Turn file permissions into chmod values",
        sfSymbol: "lock.doc",
        category: .networkSystem,
        keywords: ["chmod", "permissions", "linux", "octal", "umask", "setuid", "sticky"]
    )
    public init() {}
}
