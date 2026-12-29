// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

private let html4Names = (
    "macr plusmn acute frac12 Aring Omega sigmaf thetasym piv lsquo rsquo ldquo rdquo bdquo Dagger bull hellip image weierp real " +
    "alefsym larr uarr rarr darr harr hArr empty isin notin ni radic prop ang and or there4 sim cong asymp le ge sub sup sube supe " +
    "perp loz spades clubs hearts"
).split(separator: " ").map(String.init)

public enum HtmlEntityCodec {
    private static let reverseEntities: [String: String] = {
        var map: [String: String] = [:]
        for (_, pairs) in htmlEntityCategories {
            for (symbol, entity) in pairs {
                map[entity] = symbol
            }
        }
        return map
    }()

    private static let namedEntities: [UInt32: String] = {
        var map: [UInt32: String] = [:]
        for (_, pairs) in htmlEntityCategories {
            for (symbol, entity) in pairs {
                let scalars = symbol.unicodeScalars
                if scalars.count == 1 {
                    let cp = scalars.first!.value
                    if map[cp] == nil {
                        map[cp] = entity
                    }
                }
            }
        }
        for name in html4Names {
            let entity = "&\(name);"
            if let symbol = reverseEntities[entity] {
                let scalars = symbol.unicodeScalars
                if scalars.count == 1 {
                    map[scalars.first!.value] = entity
                }
            }
        }
        return map
    }()

    private static let entityRegex = try! NSRegularExpression(pattern: #"&(#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);"#)

    // Windows-1252 mapping for bytes 0x80...0x9F
    private static let win1252: [Int: UInt32] = [
        0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x0192, 0x84: 0x201E, 0x85: 0x2026, 0x86: 0x2020, 0x87: 0x2021,
        0x88: 0x02C6, 0x89: 0x2030, 0x8A: 0x0160, 0x8B: 0x2039, 0x8C: 0x0152, 0x8E: 0x017D,
        0x91: 0x2018, 0x92: 0x2019, 0x93: 0x201C, 0x94: 0x201D, 0x95: 0x2022, 0x96: 0x2013, 0x97: 0x2014,
        0x98: 0x02DC, 0x99: 0x2122, 0x9A: 0x0161, 0x9B: 0x203A, 0x9C: 0x0153, 0x9E: 0x017E, 0x9F: 0x0178
    ]

    public static func encode(_ input: String) -> String {
        var out = ""
        for scalar in input.unicodeScalars {
            let cp = scalar.value
            if cp == 39 { // '
                out += "&#39;"
            } else if cp > 127 || cp == 34 || cp == 38 || cp == 60 || cp == 62 {
                if let named = namedEntities[cp] {
                    out += named
                } else {
                    out += "&#\(cp);"
                }
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    public static func decode(_ input: String) -> String {
        let ns = input as NSString
        let matches = entityRegex.matches(in: input, range: NSRange(location: 0, length: ns.length))
        if matches.isEmpty { return input }
        var out = ""
        var last = 0
        for m in matches {
            if m.range.location > last {
                out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            }
            let full = ns.substring(with: m.range)
            let body = ns.substring(with: m.range(at: 1))
            if !body.hasPrefix("#") {
                out += reverseEntities[full] ?? full
            } else {
                var cp: Int64 = -1
                if body.count >= 2 && (body[body.index(body.startIndex, offsetBy: 1)] == "x" || body[body.index(body.startIndex, offsetBy: 1)] == "X") {
                    cp = Int64(String(body.dropFirst(2)), radix: 16) ?? -1
                } else {
                    cp = Int64(String(body.dropFirst()), radix: 10) ?? -1
                }
                if cp <= 0 || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF) {
                    out += "\u{FFFD}"
                } else if cp >= 0x80 && cp <= 0x9F {
                    if let mapped = win1252[Int(cp)] {
                        out.unicodeScalars.append(UnicodeScalar(mapped)!)
                    } else {
                        out.unicodeScalars.append(UnicodeScalar(UInt32(cp))!)
                    }
                } else if let scalar = UnicodeScalar(UInt32(cp)) {
                    out.unicodeScalars.append(scalar)
                } else {
                    out += "\u{FFFD}"
                }
            }
            last = m.range.location + m.range.length
        }
        if last < ns.length {
            out += ns.substring(from: last)
        }
        return out
    }

    public static func searchEntities(_ query: String) -> [(String, String)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return [] }
        var results: [(String, String)] = []
        for (_, pairs) in htmlEntityCategories {
            for (symbol, code) in pairs where symbol == q || code.range(of: q, options: .caseInsensitive) != nil {
                results.append((symbol, code))
            }
        }
        return results
    }
}

public struct HtmlEntityTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "html-entity",
        title: "HTML Entity Encoder",
        description: "Encode HTML entities, find and copy symbols",
        sfSymbol: "chevron.left.forwardslash.chevron.right",
        category: .encodersDecoders,
        keywords: ["html", "entity", "encode", "decode", "escape", "unescape", "symbol", "special character", "arrow", "currency", "copy", "unicode", "emoji"],
        accepts: [.text]
    )
    public init() {}
}
