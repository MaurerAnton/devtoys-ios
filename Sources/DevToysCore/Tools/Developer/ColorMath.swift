// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public func argb(_ a: Int, _ r: Int, _ g: Int, _ b: Int) -> UInt32 {
    (UInt32(a & 0xFF) << 24) | (UInt32(r & 0xFF) << 16) | (UInt32(g & 0xFF) << 8) | UInt32(b & 0xFF)
}

public func alphaOf(_ c: UInt32) -> Int { Int((c >> 24) & 0xFF) }
public func redOf(_ c: UInt32) -> Int { Int((c >> 16) & 0xFF) }
public func greenOf(_ c: UInt32) -> Int { Int((c >> 8) & 0xFF) }
public func blueOf(_ c: UInt32) -> Int { Int(c & 0xFF) }

public func formatHex(_ c: UInt32) -> String {
    if alphaOf(c) == 255 {
        return String(format: "#%06X", c & 0xFFFFFF)
    }
    return String(format: "#%06X%02X", c & 0xFFFFFF, alphaOf(c))
}

public let cssNamedColors: [String: UInt32] = {
    let data = "aliceblue f0f8ff antiquewhite faebd7 aqua 00ffff aquamarine 7fffd4 azure f0ffff beige f5f5dc bisque ffe4c4 " +
    "black 000000 blanchedalmond ffebcd blue 0000ff blueviolet 8a2be2 brown a52a2a burlywood deb887 cadetblue 5f9ea0 " +
    "chartreuse 7fff00 chocolate d2691e coral ff7f50 cornflowerblue 6495ed cornsilk fff8dc crimson dc143c cyan 00ffff " +
    "darkblue 00008b darkcyan 008b8b darkgoldenrod b8860b darkgray a9a9a9 darkgreen 006400 darkgrey a9a9a9 " +
    "darkkhaki bdb76b darkmagenta 8b008b darkolivegreen 556b2f darkorange ff8c00 darkorchid 9932cc darkred 8b0000 " +
    "darksalmon e9967a darkseagreen 8fbc8f darkslateblue 483d8b darkslategray 2f4f4f darkslategrey 2f4f4f " +
    "darkturquoise 00ced1 darkviolet 9400d3 deeppink ff1493 deepskyblue 00bfff dimgray 696969 dimgrey 696969 " +
    "dodgerblue 1e90ff firebrick b22222 floralwhite fffaf0 forestgreen 228b22 fuchsia ff00ff gainsboro dcdcdc " +
    "ghostwhite f8f8ff gold ffd700 goldenrod daa520 gray 808080 green 008000 greenyellow adff2f grey 808080 " +
    "honeydew f0fff0 hotpink ff69b4 indianred cd5c5c indigo 4b0082 ivory fffff0 khaki f0e68c lavender e6e6fa " +
    "lavenderblush fff0f5 lawngreen 7cfc00 lemonchiffon fffacd lightblue add8e6 lightcoral f08080 lightcyan e0ffff " +
    "lightgoldenrodyellow fafad2 lightgray d3d3d3 lightgreen 90ee90 lightgrey d3d3d3 lightpink ffb6c1 " +
    "lightsalmon ffa07a lightseagreen 20b2aa lightskyblue 87cefa lightslategray 778899 lightslategrey 778899 " +
    "lightsteelblue b0c4de lightyellow ffffe0 lime 00ff00 limegreen 32cd32 linen faf0e6 magenta ff00ff maroon 800000 " +
    "mediumaquamarine 66cdaa mediumblue 0000cd mediumorchid ba55d3 mediumpurple 9370db mediumseagreen 3cb371 " +
    "mediumslateblue 7b68ee mediumspringgreen 00fa9a mediumturquoise 48d1cc mediumvioletred c71585 " +
    "midnightblue 191970 mintcream f5fffa mistyrose ffe4e1 moccasin ffe4b5 navajowhite ffdead navy 000080 " +
    "oldlace fdf5e6 olive 808000 olivedrab 6b8e23 orange ffa500 orangered ff4500 orchid da70d6 palegoldenrod eee8aa " +
    "palegreen 98fb98 paleturquoise afeeee palevioletred db7093 papayawhip ffefd5 peachpuff ffdab9 peru cd853f " +
    "pink ffc0cb plum dda0dd powderblue b0e0e6 purple 800080 rebeccapurple 663399 red ff0000 rosybrown bc8f8f " +
    "royalblue 4169e1 saddlebrown 8b4513 salmon fa8072 sandybrown f4a460 seagreen 2e8b57 seashell fff5ee " +
    "sienna a0522d silver c0c0c0 skyblue 87ceeb slateblue 6a5acd slategray 708090 slategrey 708090 snow fffafa " +
    "springgreen 00ff7f steelblue 4682b4 tan d2b48c teal 008080 thistle d8bfd8 tomato ff6347 turquoise 40e0d0 " +
    "violet ee82ee wheat f5deb3 white ffffff whitesmoke f5f5f5 yellow ffff00 yellowgreen 9acd32"
    let parts = data.split(separator: " ").map(String.init)
    var map: [String: UInt32] = [:]
    var i = 0
    while i + 1 < parts.count {
        map[parts[i]] = UInt32(parts[i + 1], radix: 16) ?? 0
        i += 2
    }
    return map
}()

private let colorFunctionRegex = try! NSRegularExpression(pattern: #"^(rgba?|hsla?|hsva?|hsba?|hwb|lab|lch|oklch|oklab|cmyk)\((.*)\)$"#)

private func parseColorNumber(_ token: String, percentScale: Double) -> Double? {
    if token == "none" { return 0.0 }
    let val: Double?
    if token.hasSuffix("%") {
        val = Double(token.dropLast()).map { $0 * percentScale }
    } else {
        val = Double(token)
    }
    guard let v = val, v.isFinite else { return nil }
    return v
}

private func parseHueToken(_ token: String) -> Double? {
    if token == "none" { return 0.0 }
    let val: Double?
    if token.hasSuffix("deg") { val = Double(token.dropLast(3)) }
    else if token.hasSuffix("turn") { val = Double(token.dropLast(4)).map { $0 * 360.0 } }
    else if token.hasSuffix("grad") { val = Double(token.dropLast(4)).map { $0 * 0.9 } }
    else if token.hasSuffix("rad") { val = Double(token.dropLast(3)).map { $0 * 180.0 / .pi } }
    else { val = Double(token) }
    guard let v = val, v.isFinite else { return nil }
    return v
}

public func parseColor(_ input: String) -> UInt32? {
    let s = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if s.isEmpty || s.count > 200 { return nil }
    if s == "transparent" { return 0 }
    if let named = cssNamedColors[s] { return named | (0xFF << 24) }
    if s.hasPrefix("color(0x") && s.hasSuffix(")") {
        return parseColor(String(s.dropFirst(6).dropLast(1)))
    }
    if s.hasPrefix("0x") {
        let hex = String(s.dropFirst(2))
        if hex.isEmpty || !hex.allSatisfy({ isHexDigit($0) }) { return nil }
        if hex.count == 6 { return (UInt32(hex, radix: 16) ?? 0) | (0xFF << 24) }
        if hex.count == 8 { return UInt32(hex, radix: 16) }
        return nil
    }
    let hex = s.hasPrefix("#") ? String(s.dropFirst()) : s
    if !hex.isEmpty && hex.allSatisfy({ isHexDigit($0) }) {
        let full: String
        if hex.count == 3 || hex.count == 4 {
            full = hex.map { "\($0)\($0)" }.joined()
        } else if hex.count == 6 || hex.count == 8 {
            full = hex
        } else {
            return nil
        }
        let rgb = UInt32(full.prefix(6), radix: 16) ?? 0
        let a = full.count == 8 ? (UInt32(full.suffix(2), radix: 16) ?? 255) : 255
        return rgb | (a << 24)
    }
    let ns = s as NSString
    guard let m = colorFunctionRegex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
    let fn = ns.substring(with: m.range(at: 1))
    let argsStr = ns.substring(with: m.range(at: 2))
    let args = argsStr.components(separatedBy: CharacterSet(charactersIn: " \t\r\n,/")).filter { !$0.isEmpty }
    if fn == "cmyk" {
        guard args.count == 4 else { return nil }
        var vals: [Double] = []
        for a in args {
            guard let v = parseColorNumber(a, percentScale: 1.0) else { return nil }
            vals.append(max(0, min(1, v / 100.0)))
        }
        let (c, mg, y, k) = (vals[0], vals[1], vals[2], vals[3])
        return fromUnitRgb([(1 - c) * (1 - k), (1 - mg) * (1 - k), (1 - y) * (1 - k)])
    }
    guard (3...4).contains(args.count) else { return nil }
    let alpha: Double
    if args.count == 4 {
        guard let aVal = parseColorNumber(args[3], percentScale: 0.01) else { return nil }
        alpha = max(0, min(1, aVal))
    } else {
        alpha = 1.0
    }
    let a = Int((alpha * 255.0).rounded())
    switch fn {
    case "rgb", "rgba":
        var comps: [Int] = []
        for i in 0..<3 {
            guard let v = parseColorNumber(args[i], percentScale: 2.55) else { return nil }
            comps.append(max(0, min(255, Int(v.rounded()))))
        }
        return argb(a, comps[0], comps[1], comps[2])
    case "hsl", "hsla":
        guard let h = parseHueToken(args[0]),
              let sRaw = parseColorNumber(args[1], percentScale: 1.0),
              let lRaw = parseColorNumber(args[2], percentScale: 1.0) else { return nil }
        return fromUnitRgb(hslToRgb(h, max(0, min(1, sRaw / 100.0)), max(0, min(1, lRaw / 100.0))), alphaInt: a)
    case "hwb":
        guard let h = parseHueToken(args[0]),
              let wRaw = parseColorNumber(args[1], percentScale: 1.0),
              let bRaw = parseColorNumber(args[2], percentScale: 1.0) else { return nil }
        return fromUnitRgb(hwbToRgb(h, max(0, min(1, wRaw / 100.0)), max(0, min(1, bRaw / 100.0))), alphaInt: a)
    case "hsv", "hsva", "hsb", "hsba":
        guard let h = parseHueToken(args[0]),
              let sRaw = parseColorNumber(args[1], percentScale: 1.0),
              let vRaw = parseColorNumber(args[2], percentScale: 1.0) else { return nil }
        let sat = max(0, min(1, sRaw / 100.0))
        let v = max(0, min(1, vRaw / 100.0))
        return fromUnitRgb(hwbToRgb(h, (1 - sat) * v, 1 - v), alphaInt: a)
    case "lab":
        guard let l = parseColorNumber(args[0], percentScale: 1.0),
              let la = parseColorNumber(args[1], percentScale: 1.25),
              let lb = parseColorNumber(args[2], percentScale: 1.25) else { return nil }
        return labToArgb(l, la, lb, alphaInt: a)
    case "lch":
        guard let l = parseColorNumber(args[0], percentScale: 1.0),
              let cRaw = parseColorNumber(args[1], percentScale: 1.5),
              let hDeg = parseHueToken(args[2]) else { return nil }
        let c = max(0, min(1000.0, cRaw))
        let rad = hDeg * .pi / 180.0
        return labToArgb(l, c * cos(rad), c * sin(rad), alphaInt: a)
    case "oklab":
        guard let l = parseColorNumber(args[0], percentScale: 0.01),
              let oa = parseColorNumber(args[1], percentScale: 0.004),
              let ob = parseColorNumber(args[2], percentScale: 0.004) else { return nil }
        return oklchToArgb(l, hypot(oa, ob), atan2(ob, oa) * 180.0 / .pi, alphaInt: a)
    default: // oklch
        guard let l = parseColorNumber(args[0], percentScale: 0.01),
              let c = parseColorNumber(args[1], percentScale: 0.004),
              let h = parseHueToken(args[2]) else { return nil }
        return oklchToArgb(l, c, h, alphaInt: a)
    }
}

private func unitRgb(_ c: UInt32) -> [Double] {
    [Double(redOf(c)) / 255.0, Double(greenOf(c)) / 255.0, Double(blueOf(c)) / 255.0]
}

private func fromUnitRgb(_ rgb: [Double], alphaInt: Int = 255) -> UInt32 {
    func ch(_ v: Double) -> Int { Int((max(0.0, min(1.0, v)) * 255.0).rounded()) }
    return argb(alphaInt, ch(rgb[0]), ch(rgb[1]), ch(rgb[2]))
}

private func toLinear(_ v: Double) -> Double {
    v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
}

private func toGamma(_ v: Double) -> Double {
    v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1.0 / 2.4) - 0.055
}

private func linearRgb(_ c: UInt32) -> [Double] {
    unitRgb(c).map(toLinear)
}

private func hueDegrees(_ rgb: [Double]) -> Double {
    let r = rgb[0], g = rgb[1], b = rgb[2]
    let mx = max(r, g, b)
    let mn = min(r, g, b)
    let d = mx - mn
    if d == 0 { return 0 }
    let h: Double
    if mx == r {
        h = 60.0 * (((g - b) / d).truncatingRemainder(dividingBy: 6.0))
    } else if mx == g {
        h = 60.0 * ((b - r) / d + 2.0)
    } else {
        h = 60.0 * ((r - g) / d + 4.0)
    }
    return (h + 360.0).truncatingRemainder(dividingBy: 360.0)
}

public func hslToRgb(_ h: Double, _ s: Double, _ l: Double) -> [Double] {
    let c = (1.0 - abs(2.0 * l - 1.0)) * s
    let hp = ((h.truncatingRemainder(dividingBy: 360.0) + 360.0).truncatingRemainder(dividingBy: 360.0)) / 60.0
    let x = c * (1.0 - abs(hp.truncatingRemainder(dividingBy: 2.0) - 1.0))
    let idx = Int(hp)
    let rgb: (Double, Double, Double)
    switch idx {
    case 0: rgb = (c, x, 0)
    case 1: rgb = (x, c, 0)
    case 2: rgb = (0, c, x)
    case 3: rgb = (0, x, c)
    case 4: rgb = (x, 0, c)
    default: rgb = (c, 0, x)
    }
    let m = l - c / 2.0
    return [rgb.0 + m, rgb.1 + m, rgb.2 + m]
}

private func hwbToRgb(_ h: Double, _ w: Double, _ b: Double) -> [Double] {
    if w + b >= 1.0 {
        let g = w / (w + b)
        return [g, g, g]
    }
    return hslToRgb(h, 1.0, 0.5).map { $0 * (1.0 - w - b) + w }
}

private func linearToOklab(_ rgb: [Double]) -> [Double] {
    let r = rgb[0], g = rgb[1], b = rgb[2]
    let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return [
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    ]
}

public func toOklab(_ c: UInt32) -> [Double] {
    linearToOklab(linearRgb(c))
}

public func toOklch(_ c: UInt32) -> [Double] {
    let o = toOklab(c)
    let c2 = hypot(o[1], o[2])
    let h = c2 < 1e-4 ? 0.0 : (atan2(o[2], o[1]) * 180.0 / .pi + 360.0).truncatingRemainder(dividingBy: 360.0)
    return [o[0], c2, h]
}

private func oklchToLinear(_ l: Double, _ c: Double, _ h: Double) -> [Double] {
    let rad = h * .pi / 180.0
    let a = c * cos(rad)
    let b = c * sin(rad)
    let l1 = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3)
    let m1 = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3)
    let s1 = pow(l - 0.0894841775 * a - 1.2914855480 * b, 3)
    return [
        4.0767416621 * l1 - 3.3077115913 * m1 + 0.2309699292 * s1,
        -1.2684380046 * l1 + 2.6097574011 * m1 - 0.3413193965 * s1,
        -0.0041960863 * l1 - 0.7034186147 * m1 + 1.7076147010 * s1
    ]
}

private let oklabJnd = 0.02
private let maxOklchChroma = 10.0

public func oklchToArgb(_ l: Double, _ c: Double, _ h: Double, alphaInt: Int = 255) -> UInt32 {
    if l <= 0 { return argb(alphaInt, 0, 0, 0) }
    if l >= 1 { return argb(alphaInt, 255, 255, 255) }
    func clipped(_ chroma: Double) -> [Double]? {
        let rgb = oklchToLinear(l, chroma, h).map { max(0.0, min(1.0, $0)) }
        let o = linearToOklab(rgb)
        let da = o[1] - chroma * cos(h * .pi / 180.0)
        let db = o[2] - chroma * sin(h * .pi / 180.0)
        if hypot(o[0] - l, hypot(da, db)) < oklabJnd { return rgb }
        return nil
    }
    var lo = 0.0
    var hi = max(0.0, min(maxOklchChroma, c))
    let rgb: [Double]
    if let ok = clipped(hi) {
        rgb = ok
    } else {
        for _ in 0..<20 {
            let mid = (lo + hi) / 2.0
            if clipped(mid) != nil { lo = mid } else { hi = mid }
        }
        rgb = clipped(lo) ?? [pow(l, 3), pow(l, 3), pow(l, 3)]
    }
    return fromUnitRgb(rgb.map(toGamma), alphaInt: alphaInt)
}

public func toLab(_ c: UInt32) -> [Double] {
    let lrgb = linearRgb(c)
    let r = lrgb[0], g = lrgb[1], b = lrgb[2]
    let x65 = 0.41239079926595934 * r + 0.357584339383878 * g + 0.1804807884018343 * b
    let y65 = 0.21263900587151027 * r + 0.715168678767756 * g + 0.07219231536073371 * b
    let z65 = 0.01933081871559182 * r + 0.11919477979462598 * g + 0.9505321522496607 * b
    let x = 1.0479298208405488 * x65 + 0.022946793341019088 * y65 - 0.05019222954313557 * z65
    let y = 0.029627815688159344 * x65 + 0.990434484573249 * y65 - 0.01707382502938514 * z65
    let z = -0.009243058152591178 * x65 + 0.015055144896577895 * y65 + 0.7518742899580008 * z65
    func f(_ t: Double) -> Double { t > 216.0 / 24389.0 ? cbrt(t) : (24389.0 / 27.0 * t + 16.0) / 116.0 }
    let fx = f(x / (0.3457 / 0.3585))
    let fy = f(y)
    let fz = f(z / ((1.0 - 0.3457 - 0.3585) / 0.3585))
    return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)]
}

public func labToArgb(_ l: Double, _ a: Double, _ b: Double, alphaInt: Int = 255) -> UInt32 {
    if l <= 0 { return argb(alphaInt, 0, 0, 0) }
    if l >= 100 { return argb(alphaInt, 255, 255, 255) }
    let fy = (l + 16.0) / 116.0
    func inverse(_ t: Double) -> Double {
        let t3 = t * t * t
        return t3 > 216.0 / 24389.0 ? t3 : (116.0 * t - 16.0) * 27.0 / 24389.0
    }
    let x = inverse(fy + max(-1000.0, min(1000.0, a)) / 500.0) * (0.3457 / 0.3585)
    let y = inverse(fy)
    let z = inverse(fy - max(-1000.0, min(1000.0, b)) / 200.0) * ((1.0 - 0.3457 - 0.3585) / 0.3585)
    let o = linearToOklab([
        3.1341357598926773 * x - 1.617385676966263 * y - 0.4906624202927374 * z,
        -0.9787954559040327 * x + 1.916254188588353 * y + 0.033442984116202286 * z,
        0.07195541298945822 * x - 0.22897667482785783 * y + 1.4053860110387872 * z
    ])
    return oklchToArgb(o[0], hypot(o[1], o[2]), atan2(o[2], o[1]) * 180.0 / .pi, alphaInt: alphaInt)
}

public func formatColorNumber(_ v: Double, decimals: Int, roundDown: Bool = false) -> String {
    let scale = pow(10.0, Double(decimals))
    let scaled = roundDown ? floor(v * scale + 1e-12) : (v * scale).rounded()
    let rounded = scaled / scale
    if abs(rounded) < 1e-12 { return "0" }
    var s = String(format: "%.\(decimals)f", rounded)
    if s.contains(".") {
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
    }
    return s == "-0" ? "0" : s
}

private func pctStr(_ v: Double) -> String {
    formatColorNumber(v * 100.0, decimals: 1) + "%"
}

public func nearestNamedColor(_ c: UInt32) -> String {
    let target = toOklab(c)
    var bestName = ""
    var bestDist = Double.infinity
    for (name, rgb) in cssNamedColors {
        let o = toOklab(rgb | (0xFF << 24))
        let d = pow(o[0] - target[0], 2) + pow(o[1] - target[1], 2) + pow(o[2] - target[2], 2)
        if d < bestDist {
            bestDist = d
            bestName = name
        }
    }
    return bestName
}

public func colorFormats(_ c: UInt32) -> [(String, String)] {
    let r = redOf(c), g = greenOf(c), b = blueOf(c)
    let a = alphaOf(c)
    let opaque = a == 255
    let alpha = formatColorNumber(Double(a) / 255.0, decimals: 3)
    let slashAlpha = opaque ? "" : " / \(alpha)"
    let unit = unitRgb(c)
    let mx = unit.max() ?? 0.0
    let mn = unit.min() ?? 0.0
    let h = formatColorNumber(hueDegrees(unit), decimals: 1)
    let l = (mx + mn) / 2.0
    let sHsl = mx == mn ? 0.0 : (mx - mn) / (1.0 - abs(2.0 * l - 1.0))
    let sHsv = mx == 0.0 ? 0.0 : (mx - mn) / mx
    let k = 1.0 - mx
    let cmy = k >= 1.0 ? [0.0, 0.0, 0.0] : unit.map { (1.0 - $0 - k) / (1.0 - k) }
    let lab = toLab(c)
    let labC = hypot(lab[1], lab[2])
    let labH = labC < 0.01 ? 0.0 : (atan2(lab[2], lab[1]) * 180.0 / .pi + 360.0).truncatingRemainder(dividingBy: 360.0)
    let ok = toOklab(c)
    let oklch = toOklch(c)
    let name = nearestNamedColor(c)
    let exactName = cssNamedColors[name] == (c & 0xFFFFFF) && opaque
    let argbHex = String(format: "%08X", c)
    return [
        ("Hex", formatHex(c)),
        ("RGB", opaque ? "rgb(\(r), \(g), \(b))" : "rgba(\(r), \(g), \(b), \(alpha))"),
        ("HSL", opaque ? "hsl(\(h), \(pctStr(sHsl)), \(pctStr(l)))" : "hsla(\(h), \(pctStr(sHsl)), \(pctStr(l)), \(alpha))"),
        ("HSV", "hsv(\(h), \(pctStr(sHsv)), \(pctStr(mx)))"),
        ("HWB", "hwb(\(h) \(pctStr(mn)) \(pctStr(1.0 - mx))\(slashAlpha)"),
        ("CMYK", "cmyk(\(pctStr(cmy[0])), \(pctStr(cmy[1])), \(pctStr(cmy[2])), \(pctStr(k)))"),
        ("Lab", "lab(\(formatColorNumber(lab[0], decimals: 2)) \(formatColorNumber(lab[1], decimals: 2)) \(formatColorNumber(lab[2], decimals: 2))\(slashAlpha)"),
        ("LCH", "lch(\(formatColorNumber(lab[0], decimals: 2)) \(formatColorNumber(labC, decimals: 2)) \(formatColorNumber(labH, decimals: 1))\(slashAlpha)"),
        ("OKLab", "oklab(\(formatColorNumber(ok[0], decimals: 4)) \(formatColorNumber(ok[1], decimals: 4)) \(formatColorNumber(ok[2], decimals: 4))\(slashAlpha)"),
        ("OKLCH", "oklch(\(formatColorNumber(oklch[0], decimals: 4)) \(formatColorNumber(oklch[1], decimals: 4)) \(formatColorNumber(oklch[2], decimals: 1))\(slashAlpha)"),
        ("Android hex", "#\(argbHex)"),
        ("Android int", "\(c)"),
        ("Compose", "Color(0x\(argbHex))"),
        ("SwiftUI", "Color(red: \(formatColorNumber(unit[0], decimals: 3)), green: \(formatColorNumber(unit[1], decimals: 3)), blue: \(formatColorNumber(unit[2], decimals: 3)), opacity: \(alpha))"),
        ("Name", exactName ? name : "≈ \(name)")
    ]
}

public func monochromatic(_ hsv: [Double]) -> [[Double]] {
    let minV = 0.15, maxV = 0.95
    let v = hsv[2]
    let lighter = max(0, min(3, Int((((maxV - v) / (maxV - minV)) * 3.0).rounded())))
    let darker = 3 - lighter
    var values: [Double] = []
    if lighter > 0 {
        for i in 0..<lighter {
            values.append(v + (maxV - v) * Double(i + 1) / Double(lighter))
        }
    }
    if darker > 0 {
        for i in 0..<darker {
            values.append(v - (v - minV) * Double(i + 1) / Double(darker))
        }
    }
    let all = values.map { [hsv[0], hsv[1], $0] } + [hsv]
    return all.sorted { ($0[2]) > ($1[2]) }
}

public let scaleSteps = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950]

public func tintScale(_ base: UInt32) -> [(Int, UInt32)] {
    let (l, c, h) = (toOklch(base)[0], toOklch(base)[1], toOklch(base)[2])
    let lightest = max(l, 0.975)
    let darkest = min(0.2, l * 0.5)
    let moves = [0.92, 0.82, 0.64, 0.44, 0.22, 0.0, -0.18, -0.38, -0.56, -0.74, -0.86]
    return zip(scaleSteps, moves).map { step, f in
        if f == 0.0 {
            return (step, base | (0xFF << 24))
        } else if f > 0 {
            return (step, oklchToArgb(l + (lightest - l) * f, c * (1.0 - 0.7 * f), h))
        } else {
            return (step, oklchToArgb(l + (l - darkest) * f, c * (1.0 + 0.3 * f), h))
        }
    }
}

public enum ScaleFormat: String, CaseIterable, Sendable {
    case css = "CSS"
    case tailwind = "TAILWIND"
    case android = "ANDROID"
    case compose = "COMPOSE"
    case json = "JSON"

    public var label: String {
        switch self {
        case .css: return "CSS variables"
        case .tailwind: return "Tailwind config"
        case .android: return "Android colors.xml"
        case .compose: return "Compose"
        case .json: return "Design tokens (JSON)"
        }
    }
}

public func exportScale(_ scale: [(Int, UInt32)], format: ScaleFormat, name: String = "primary") -> String {
    func hex(_ c: UInt32) -> String { String(format: "#%06X", c & 0xFFFFFF) }
    let cap = name.prefix(1).uppercased() + name.dropFirst()
    switch format {
    case .css:
        return ":root {\n" + scale.map { "  --\(name)-\($0.0): \(hex($0.1));" }.joined(separator: "\n") + "\n}"
    case .tailwind:
        return "colors: {\n  \(name): {\n" + scale.map { "    \($0.0): '\(hex($0.1))'" }.joined(separator: ",\n") + "\n  }\n}"
    case .android:
        return "<resources>\n" + scale.map { "    <color name=\"\(name)_\($0.0)\">\(hex($0.1))</color>" }.joined(separator: "\n") + "\n</resources>"
    case .compose:
        return scale.map { String(format: "val %@%d = Color(0x%08X)", String(cap), $0.0, $0.1) }.joined(separator: "\n")
    case .json:
        return "{\n  \"\(name)\": {\n" + scale.map { "    \"\($0.0)\": { \"$type\": \"color\", \"$value\": \"\(hex($0.1))\" }" }.joined(separator: ",\n") + "\n  }\n}"
    }
}

public func ratioText(_ ratio: Double) -> String {
    "\(formatColorNumber(ratio, decimals: 2, roundDown: true)):1"
}

public func compositeOver(_ fg: UInt32, _ bg: UInt32) -> UInt32 {
    let base = alphaOf(bg) == 255 ? bg : compositeOver(bg, 0xFFFFFFFF)
    let a = Double(alphaOf(fg)) / 255.0
    func mix(_ f: Int, _ b: Int) -> Int {
        Int((Double(f) * a + Double(b) * (1.0 - a)).rounded())
    }
    return argb(255, mix(redOf(fg), redOf(base)), mix(greenOf(fg), greenOf(base)), mix(blueOf(fg), blueOf(base)))
}

public func relativeLuminance(_ c: UInt32) -> Double {
    let l = linearRgb(c)
    return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
}

public func contrastRatio(_ fg: UInt32, _ bg: UInt32) -> Double {
    let back = compositeOver(bg, 0xFFFFFFFF)
    let l1 = relativeLuminance(compositeOver(fg, back))
    let l2 = relativeLuminance(back)
    return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
}

public func suggestForeground(_ fg: UInt32, _ bg: UInt32, target: Double) -> UInt32? {
    if contrastRatio(fg, bg) >= target { return fg }
    let (l, c, h) = (toOklch(fg)[0], toOklch(fg)[1], toOklch(fg)[2])
    let alpha = alphaOf(fg)
    let goal = target + 0.02
    func at(_ lightness: Double) -> UInt32 { oklchToArgb(lightness, c, h, alphaInt: alpha) }
    var best: (lightness: Double, color: UInt32)? = nil
    for end in [0.0, 1.0] {
        if contrastRatio(at(end), bg) < goal { continue }
        var fail = l
        var pass = end
        for _ in 0..<30 {
            let mid = (fail + pass) / 2.0
            if contrastRatio(at(mid), bg) >= goal { pass = mid } else { fail = mid }
        }
        if best == nil || abs(pass - l) < abs(best!.lightness - l) {
            best = (pass, at(pass))
        }
    }
    return best?.color
}

public func suggestReadable(_ fg: UInt32, _ bg: UInt32, target: Double) -> UInt32? {
    func at(_ alpha: Int) -> UInt32? {
        suggestForeground((fg & 0xFFFFFF) | (UInt32(alpha) << 24), bg, target: target)
    }
    if let res = at(alphaOf(fg)) { return res }
    if at(255) == nil { return nil }
    var fail = alphaOf(fg)
    var pass = 255
    while pass - fail > 1 {
        let mid = (fail + pass) / 2
        if at(mid) != nil { pass = mid } else { fail = mid }
    }
    return at(pass)
}

public let comfortMaxContrast = 15.0

public func softenForeground(_ fg: UInt32, _ bg: UInt32, maxRatio: Double) -> UInt32 {
    if contrastRatio(fg, bg) <= maxRatio { return fg }
    let oklch = toOklch(fg)
    let alpha = alphaOf(fg)
    let goal = maxRatio - 0.02
    func at(_ lightness: Double) -> UInt32 { oklchToArgb(lightness, oklch[1], oklch[2], alphaInt: alpha) }
    var tooHigh = oklch[0]
    var ok = toOklch(compositeOver(bg, 0xFFFFFFFF))[0]
    for _ in 0..<30 {
        let mid = (tooHigh + ok) / 2.0
        if contrastRatio(at(mid), bg) <= goal { ok = mid } else { tooHigh = mid }
    }
    return at(ok)
}

public enum ColorVision: String, CaseIterable, Sendable {
    case protanopia = "PROTANOPIA"
    case deuteranopia = "DEUTERANOPIA"
    case tritanopia = "TRITANOPIA"

    public var label: String {
        switch self {
        case .protanopia: return "Protanopia"
        case .deuteranopia: return "Deuteranopia"
        case .tritanopia: return "Tritanopia"
        }
    }

    private var matrix: [Double] {
        switch self {
        case .protanopia:
            return [0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216, -0.003882, -0.048116, 1.051998]
        case .deuteranopia:
            return [0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881]
        case .tritanopia:
            return [1.255528, -0.076749, -0.178779, -0.078411, 0.930809, 0.147602, 0.004733, 0.691367, 0.303900]
        }
    }

    public func simulate(_ c: UInt32) -> UInt32 {
        let lin = linearRgb(c)
        let m = matrix
        let out = (0..<3).map { i in
            toGamma(max(0.0, min(1.0, m[3 * i] * lin[0] + m[3 * i + 1] * lin[1] + m[3 * i + 2] * lin[2])))
        }
        return fromUnitRgb(out, alphaInt: alphaOf(c))
    }
}

public struct ColorPickerTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "color-picker",
        title: "Color Converter",
        description: "Convert colors between HEX, RGB, HSL and HSV",
        sfSymbol: "paintpalette",
        category: .graphics,
        keywords: ["color", "hex", "rgb", "hsl", "hsv", "oklch", "oklab", "lab", "cmyk", "picker", "converter"]
    )
    public init() {}
}

public struct ColorPaletteTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "color-palette",
        title: "Color Palette Generator",
        description: "Build matching color schemes from one color",
        sfSymbol: "swatchpalette",
        category: .graphics,
        keywords: ["color", "palette", "scheme", "complementary", "triadic", "analogous", "tailwind", "scale"]
    )
    public init() {}
}

public struct ContrastCheckerTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "contrast-checker",
        title: "Contrast Checker",
        description: "Check WCAG contrast between two colors",
        sfSymbol: "circle.lefthalf.filled",
        category: .graphics,
        keywords: ["contrast", "wcag", "accessibility", "color", "a11y", "colorblind", "ratio"]
    )
    public init() {}
}
