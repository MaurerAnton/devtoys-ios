// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CoreImage
import CoreGraphics
import UIKit
import Vision

public struct BitMatrix: Equatable, Sendable {
    public let width: Int
    public let height: Int
    private var bits: [Bool]

    public init(width: Int, height: Int) {
        self.width = max(0, width)
        self.height = max(0, height)
        self.bits = Array(repeating: false, count: self.width * self.height)
    }

    public func get(_ x: Int, _ y: Int) -> Bool {
        guard x >= 0 && x < width && y >= 0 && y < height else { return false }
        return bits[y * width + x]
    }

    public mutating func set(_ x: Int, _ y: Int, _ value: Bool = true) {
        guard x >= 0 && x < width && y >= 0 && y < height else { return }
        bits[y * width + x] = value
    }

    public static func from1DRuns(_ runs: [(Int, Bool)]) -> BitMatrix {
        let total = runs.reduce(0) { $0 + $1.0 }
        var m = BitMatrix(width: total, height: 1)
        var x = 0
        for (len, dark) in runs {
            if dark {
                for k in 0..<len { m.set(x + k, 0, true) }
            }
            x += len
        }
        return m
    }
}

public enum BarcodeEncodeError: Error, LocalizedError, Equatable {
    case invalid(String)
    public var errorDescription: String? {
        switch self {
        case .invalid(let msg): return msg
        }
    }
}

public func encodeBarcode(input: String, kind: BarcodeKind, options: BarcodeOptions = BarcodeOptions()) throws -> BitMatrix {
    guard !input.isEmpty else {
        throw BarcodeEncodeError.invalid("Enter the content to encode.")
    }
    if let validationError = validateBarcodeInput(input, kind: kind) {
        throw BarcodeEncodeError.invalid(validationError)
    }
    let gs1 = options.gs1 && kind.supportsGs1
    if gs1 && !input.allSatisfy({ ($0.asciiValue ?? 128) < 128 }) {
        throw BarcodeEncodeError.invalid("GS1 data takes ASCII characters only.")
    }
    switch kind {
    case .qr:
        return try encodeCoreImageQR(input: input, ec: options.ec)
    case .aztec:
        return try encodeCoreImageAztec(input: input, ec: options.ec)
    case .pdf417:
        return try encodeCoreImagePDF417(input: input, ec: options.ec, compact: options.pdfCompact)
    case .code128:
        return try encodeCode128(gs1 ? "\u{00F1}" + input : input)
    case .code39:
        return try encodeCode39(input)
    case .code93:
        return try encodeCode93(input)
    case .ean13:
        return try encodeEAN13(withCheckDigit(input, kind: .ean13))
    case .ean8:
        return try encodeEAN8(withCheckDigit(input, kind: .ean8))
    case .upcA:
        return try encodeUPCA(withCheckDigit(input, kind: .upcA))
    case .upcE:
        return try encodeUPCE(withCheckDigit(input, kind: .upcE))
    case .itf:
        return try encodeITF(input)
    case .codabar:
        return try encodeCodabar(input)
    case .dataMatrix:
        return try encodeDataMatrixSymbol(input: input, gs1: gs1)
    }
}

// ---- CoreImage helpers for QR / Aztec / PDF417 ----

private func renderCIImageToBitMatrix(_ image: CIImage, targetWidth: Int) throws -> BitMatrix {
    let extent = image.extent.integral
    let w = Int(extent.width)
    let h = Int(extent.height)
    guard w > 0, h > 0 else {
        throw BarcodeEncodeError.invalid("Could not create the code.")
    }
    let context = CIContext(options: [.workingColorSpace: NSNull()])
    guard let cgImage = context.createCGImage(image, from: extent) else {
        throw BarcodeEncodeError.invalid("Could not rasterize the code.")
    }
    var pixels = [UInt8](repeating: 0, count: w * h)
    let colorSpace = CGColorSpaceCreateDeviceGray()
    guard let ctx = CGContext(
        data: &pixels,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: w,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.none.rawValue
    ) else {
        throw BarcodeEncodeError.invalid("Could not read the rendered code.")
    }
    ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))

    // Find bounding box of dark pixels
    var minX = w, maxX = -1, minY = h, maxY = -1
    for y in 0..<h {
        for x in 0..<w {
            if pixels[y * w + x] < 128 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }
    guard maxX >= minX, maxY >= minY else {
        throw BarcodeEncodeError.invalid("Could not render a visible code.")
    }
    let boxW = maxX - minX + 1
    let boxH = maxY - minY + 1
    let scale = max(1, targetWidth / max(1, min(boxW, boxH)))
    // For PDF417 / wide codes, step by scale along x and y
    let sampleScale = max(1, min(scale, min(boxW, boxH) / 10))
    let outW = max(1, (boxW + sampleScale - 1) / sampleScale)
    let outH = max(1, (boxH + sampleScale - 1) / sampleScale)
    var matrix = BitMatrix(width: outW, height: outH)
    for oy in 0..<outH {
        let sy = min(h - 1, minY + oy * sampleScale + sampleScale / 2)
        for ox in 0..<outW {
            let sx = min(w - 1, minX + ox * sampleScale + sampleScale / 2)
            if pixels[sy * w + sx] < 128 {
                matrix.set(ox, oy, true)
            }
        }
    }
    return matrix
}

private func encodeCoreImageQR(input: String, ec: EcLevel) throws -> BitMatrix {
    let filter = CIFilter(name: "CIQRCodeGenerator")
    filter?.setValue(Data(input.utf8), forKey: "inputMessage")
    filter?.setValue(ec.rawValue, forKey: "inputCorrectionLevel")
    guard let output = filter?.outputImage else {
        throw BarcodeEncodeError.invalid("QR code cannot encode this content.")
    }
    // Scale up for clean module extraction
    let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
    return try renderCIImageToBitMatrix(scaled, targetWidth: 290)
}

private func encodeCoreImageAztec(input: String, ec: EcLevel) throws -> BitMatrix {
    let filter = CIFilter(name: "CIAztecCodeGenerator")
    filter?.setValue(Data(input.utf8), forKey: "inputMessage")
    filter?.setValue(Float(ec.aztecPercent), forKey: "inputCorrectionLevel")
    filter?.setValue(2.0, forKey: "inputLayers")
    guard let output = filter?.outputImage else {
        throw BarcodeEncodeError.invalid("Aztec cannot encode this content.")
    }
    let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
    return try renderCIImageToBitMatrix(scaled, targetWidth: 290)
}

private func encodeCoreImagePDF417(input: String, ec: EcLevel, compact: Bool) throws -> BitMatrix {
    let filter = CIFilter(name: "CIPDF417BarcodeGenerator")
    filter?.setValue(Data(input.utf8), forKey: "inputMessage")
    filter?.setValue(Float(ec.pdfLevel), forKey: "inputMinHeight")
    filter?.setValue(2.0, forKey: "inputMaxWidth")
    filter?.setValue(0.0, forKey: "inputMinWidth")
    guard let output = filter?.outputImage else {
        throw BarcodeEncodeError.invalid("PDF417 cannot encode this content.")
    }
    // Downsample by 10 to recover module rows
    let extent = output.extent.integral
    let w = Int(extent.width)
    let h = Int(extent.height)
    let context = CIContext(options: [.workingColorSpace: NSNull()])
    guard let cgImage = context.createCGImage(output, from: extent) else {
        throw BarcodeEncodeError.invalid("PDF417 cannot render this content.")
    }
    var pixels = [UInt8](repeating: 255, count: w * h)
    if let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) {
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    let cols = max(1, w / 10)
    let rows = max(1, h / 10)
    var matrix = BitMatrix(width: cols, height: rows)
    for r in 0..<rows {
        let sy = min(h - 1, r * 10 + 5)
        for c in 0..<cols {
            let sx = min(w - 1, c * 10 + 5)
            if pixels[sy * w + sx] < 128 {
                matrix.set(c, r, true)
            }
        }
    }
    return matrix
}

// ---- 1D Barcode Encoders ----

// Code 128 patterns (106 entries, bar/space/bar/space/bar/space widths)
private let code128Patterns: [[Int]] = [
    [2,1,2,2,2,2],[2,2,2,1,2,2],[2,2,2,2,2,1],[1,2,1,2,2,3],[1,2,1,3,2,2],
    [1,3,1,2,2,2],[1,2,2,2,1,3],[1,2,2,3,1,2],[1,3,2,2,1,2],[2,2,1,2,1,3],
    [2,2,1,3,1,2],[2,3,1,2,1,2],[1,1,2,2,3,2],[1,2,2,1,3,2],[1,2,2,2,3,1],
    [1,1,3,2,2,2],[1,2,3,1,2,2],[1,2,3,2,2,1],[2,2,3,2,1,1],[2,2,1,1,3,2],
    [2,2,1,2,3,1],[2,1,3,2,1,2],[2,2,3,1,1,2],[3,1,2,1,3,1],[3,1,1,2,2,2],
    [3,2,1,1,2,2],[3,2,1,2,2,1],[3,1,2,2,1,2],[3,2,2,1,1,2],[3,2,2,2,1,1],
    [2,1,2,1,2,3],[2,1,2,3,2,1],[2,3,2,1,2,1],[1,1,1,3,2,3],[1,3,1,1,2,3],
    [1,3,1,3,2,1],[1,1,2,3,1,3],[1,3,2,1,1,3],[1,3,2,3,1,1],[2,1,1,3,1,3],
    [2,3,1,1,1,3],[2,3,1,3,1,1],[1,1,2,1,3,3],[1,1,2,3,3,1],[1,3,2,1,3,1],
    [1,1,3,1,2,3],[1,1,3,3,2,1],[1,3,3,1,2,1],[3,1,3,1,2,1],[2,1,1,3,3,1],
    [2,3,1,1,3,1],[2,1,3,1,1,3],[2,1,3,3,1,1],[2,1,3,1,3,1],[3,1,1,1,2,3],
    [3,1,1,3,2,1],[3,3,1,1,2,1],[3,1,2,1,1,3],[3,1,2,3,1,1],[3,3,2,1,1,1],
    [3,1,4,1,1,1],[2,2,1,4,1,1],[4,3,1,1,1,1],[1,1,1,2,2,4],[1,1,1,4,2,2],
    [1,2,1,1,2,4],[1,2,1,4,2,1],[1,4,1,1,2,2],[1,4,1,2,2,1],[1,1,2,2,1,4],
    [1,1,2,4,1,2],[1,2,2,1,1,4],[1,2,2,4,1,1],[1,4,2,1,1,2],[1,4,2,2,1,1],
    [2,4,1,2,1,1],[2,2,1,1,1,4],[4,1,3,1,1,1],[2,4,1,1,1,2],[1,3,4,1,1,1],
    [1,1,1,2,4,2],[1,2,1,1,4,2],[1,2,1,2,4,1],[1,1,4,2,1,2],[1,2,4,1,1,2],
    [1,2,4,2,1,1],[4,1,1,2,1,2],[4,2,1,1,1,2],[4,2,1,2,1,1],[2,1,2,1,4,1],
    [2,1,4,1,2,1],[4,1,2,1,2,1],[1,1,1,1,4,3],[1,1,1,3,4,1],[1,3,1,1,4,1],
    [1,1,4,1,1,3],[1,1,4,3,1,1],[4,1,1,1,1,3],[4,1,1,3,1,1],[1,1,3,1,4,1],
    [1,1,4,1,3,1],[3,1,1,1,4,1],[4,1,1,1,3,1],[2,1,1,4,1,2],[2,1,1,2,1,4],
    [2,1,1,2,3,2],[2,3,3,1,1,1,2] // stop code 106
]

private func encodeCode128(_ input: String) throws -> BitMatrix {
    // Code Set B for ASCII 32..127, with Shift/C switching for control / FNC1
    var codes: [Int] = []
    var sum = 105 // Start B
    var checksumPos = 1
    func append(_ code: Int) {
        codes.append(code)
        sum += code * checksumPos
        checksumPos += 1
    }
    for scalar in input.unicodeScalars {
        let v = Int(scalar.value)
        if v == 0xF1 {
            // FNC1 in Code Set B is value 102
            append(102)
        } else if v >= 32 && v <= 127 {
            append(v - 32)
        } else {
            throw BarcodeEncodeError.invalid("Code 128 cannot encode this character.")
        }
    }
    let checksum = sum % 103
    codes.append(checksum)
    var runs: [(Int, Bool)] = []
    func appendPattern(_ p: [Int]) {
        for (i, len) in p.enumerated() {
            runs.append((len, i % 2 == 0))
        }
    }
    appendPattern(code128Patterns[105])
    for c in codes {
        appendPattern(code128Patterns[c])
    }
    appendPattern(code128Patterns[106])
    return BitMatrix.from1DRuns(runs)
}

// Code 39
private let code39Table: [Character: String] = [
    "0": "nnnwwnwnn", "1": "wnnwnnnnw", "2": "nnwwnnnnw", "3": "wnwwnnnnn",
    "4": "nnnwwnnnw", "5": "wnnwwnnnn", "6": "nnwwwnnnn", "7": "nnnwnnwnw",
    "8": "wnnwnnwnn", "9": "nnwwnnwnn", "A": "wnnnnwnnw", "B": "nnwnnwnnw",
    "C": "wnwnnwnnn", "D": "nnnnwwnnw", "E": "wnnnwwnnn", "F": "nnwnwwnnn",
    "G": "nnnnnwwnw", "H": "wnnnnwwnn", "I": "nnwnnwwnn", "J": "nnnnwwwnn",
    "K": "wnnnnnnww", "L": "nnwnnnnww", "M": "wnwnnnnwn", "N": "nnnnwnnww",
    "O": "wnnnwnnwn", "P": "nnwnwnnwn", "Q": "nnnnnnwww", "R": "wnnnnnwwn",
    "S": "nnwnnnwwn", "T": "nnnnwnwwn", "U": "wwnnnnnnw", "V": "nwwnnnnnw",
    "W": "wwwnnnnnn", "X": "nwnnwnnnw", "Y": "wwnnwnnnn", "Z": "nwwnwnnnn",
    "-": "nwnnnnwnw", ".": "wwnnnnwnn", " ": "nwwnnnwnn", "$": "nwnwnwnnn",
    "/": "nwnwnnnwn", "+": "nwnnnwnwn", "%": "nnnwnwnwn", "*": "nwnnwnwnn"
]

private func encodeCode39(_ input: String) throws -> BitMatrix {
    let full = "*" + input.uppercased() + "*"
    var runs: [(Int, Bool)] = []
    for ch in full {
        guard let pattern = code39Table[ch] else {
            throw BarcodeEncodeError.invalid("Code 39 cannot encode '\(ch)'.")
        }
        for (i, c) in pattern.enumerated() {
            let w = (c == "w") ? 3 : 1
            runs.append((w, i % 2 == 0))
        }
        runs.append((1, false)) // inter-character gap
    }
    return BitMatrix.from1DRuns(runs)
}

// Code 93
private let code93Patterns: [Int] = [
    0x114, 0x148, 0x144, 0x142, 0x128, 0x124, 0x122, 0x150, 0x112, 0x10A,
    0x1A8, 0x1A4, 0x1A2, 0x194, 0x192, 0x18A, 0x168, 0x164, 0x162, 0x134,
    0x11A, 0x158, 0x14C, 0x146, 0x12C, 0x116, 0x1B4, 0x1B2, 0x1AC, 0x1A6,
    0x196, 0x19A, 0x16C, 0x166, 0x136, 0x13A, // 0-9, A-Z
    0x12E, 0x1D4, 0x1D2, 0x1CA, 0x16E, 0x176, 0x1AE, // - . space $ / + %
    0x126, 0x1DA, 0x1D6, 0x132, 0x15E // $ / + % <-> + 0-3
]
private let code93Values: [Character: Int] = {
    var map: [Character: Int] = [:]
    for (i, c) in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-. $/+%".enumerated() {
        map[c] = i
    }
    return map
}()
private let code93Stop = 0x15E

private func encodeCode93(_ input: String) throws -> BitMatrix {
    var values: [Int] = []
    for ch in input.uppercased() {
        guard let v = code93Values[ch] else {
            throw BarcodeEncodeError.invalid("Code 93 cannot encode '\(ch)'.")
        }
        values.append(v)
    }
    func checksum(_ vals: [Int]) -> Int {
        var sum = 0
        for (i, v) in vals.reversed().enumerated() {
            let weight = (i % 20) + 1
            sum += v * weight
        }
        return sum % 47
    }
    let c = checksum(values)
    values.append(c)
    let k = checksum(values)
    values.append(k)
    var runs: [(Int, Bool)] = []
    func appendSymbol(_ pattern: Int) {
        for i in 0..<9 {
            let dark = ((pattern >> (8 - i)) & 1) == 1
            if let last = runs.last, last.1 == dark {
                runs[runs.count - 1].0 += 1
            } else {
                runs.append((1, dark))
            }
        }
    }
    appendSymbol(0x114) // Start *
    for v in values { appendSymbol(code93Patterns[v]) }
    appendSymbol(code93Stop)
    runs.append((1, false))
    return BitMatrix.from1DRuns(runs)
}

// EAN / UPC helpers
private let eanL: [String] = [
    "0001101","0011001","0010011","0111101","0100011",
    "0110001","0101111","0111011","0110111","0001011"
]
private let eanG: [String] = [
    "0100111","0110011","0011011","0100001","0011101",
    "0111001","0000101","0010001","0001001","0010111"
]
private let eanR: [String] = [
    "1110010","1100110","1101100","1000010","1011100",
    "1001110","1010000","1000100","1001000","1110100"
]
private let ean13Parity: [String] = [
    "LLLLLL","LLGLGG","LLGGLG","LLGGGL","LGLLGG",
    "LGGLLG","LGGGLL","LGLGLG","LGLGGL","LGGLGL"
]

private func encodeEAN13(_ digits: String) throws -> BitMatrix {
    let chars = Array(digits)
    guard chars.count == 13, chars.allSatisfy({ $0.isNumber }) else {
        throw BarcodeEncodeError.invalid("EAN-13 needs 13 digits.")
    }
    var bits = "101"
    let first = Int(String(chars[0])) ?? 0
    let parity = Array(ean13Parity[first])
    for i in 0..<12 {
        let d = Int(String(chars[i + 1])) ?? 0
        let p = (i < 6) ? String(parity[i]) : "R"
        switch p {
        case "L": bits += eanL[d]
        case "G": bits += eanG[d]
        default: bits += eanR[d]
        }
    }
    bits += "101"
    return BitMatrix.from1DRuns(bitsToRuns(bits))
}

private func encodeEAN8(_ digits: String) throws -> BitMatrix {
    let chars = Array(digits)
    guard chars.count == 8, chars.allSatisfy({ $0.isNumber }) else {
        throw BarcodeEncodeError.invalid("EAN-8 needs 8 digits.")
    }
    var bits = "101"
    for i in 0..<4 { bits += eanL[Int(String(chars[i])) ?? 0] }
    bits += "01010"
    for i in 4..<8 { bits += eanR[Int(String(chars[i])) ?? 0] }
    bits += "101"
    return BitMatrix.from1DRuns(bitsToRuns(bits))
}

private func encodeUPCA(_ digits: String) throws -> BitMatrix {
    let chars = Array(digits)
    guard chars.count == 12, chars.allSatisfy({ $0.isNumber }) else {
        throw BarcodeEncodeError.invalid("UPC-A needs 12 digits.")
    }
    var bits = "101"
    for i in 0..<6 { bits += eanL[Int(String(chars[i])) ?? 0] }
    bits += "01010"
    for i in 6..<12 { bits += eanR[Int(String(chars[i])) ?? 0] }
    bits += "101"
    return BitMatrix.from1DRuns(bitsToRuns(bits))
}

private func encodeUPCE(_ digits: String) throws -> BitMatrix {
    let chars = Array(digits)
    guard chars.count == 8, chars.allSatisfy({ $0.isNumber }) else {
        throw BarcodeEncodeError.invalid("UPC-E needs 8 digits.")
    }
    let parityMap: [Character: String] = [
        "0": "GGGLLL", "1": "GGLGLL", "2": "GGLLGL", "3": "GGLLLG",
        "4": "GLGGLL", "5": "GLLGGL", "6": "GLLLGG", "7": "GLGLGL",
        "8": "GLGLLG", "9": "GLLGLG"
    ]
    let parity = Array(parityMap[chars[0]] ?? "GGGLLL")
    var bits = "101"
    for i in 0..<6 {
        let d = Int(String(chars[i + 1])) ?? 0
        bits += (parity[i] == "G") ? eanG[d] : eanL[d]
    }
    bits += "010101"
    return BitMatrix.from1DRuns(bitsToRuns(bits))
}

private func bitsToRuns(_ bits: String) -> [(Int, Bool)] {
    var runs: [(Int, Bool)] = []
    for ch in bits {
        let dark = (ch == "1")
        if let last = runs.last, last.1 == dark {
            runs[runs.count - 1].0 += 1
        } else {
            runs.append((1, dark))
        }
    }
    return runs
}

// ITF (Interleaved 2 of 5)
private let itfPatterns: [String] = [
    "nnwwn","wnnnw","nwnnw","wwnnn","nnwnw",
    "wnwnn","nwwnn","nnnww","wnnwn","nwnwn"
]

private func encodeITF(_ digits: String) throws -> BitMatrix {
    let chars = Array(digits)
    guard chars.count % 2 == 0, chars.allSatisfy({ $0.isNumber }) else {
        throw BarcodeEncodeError.invalid("ITF needs an even number of digits.")
    }
    var bits = "1010" // start
    for i in stride(from: 0, to: chars.count, by: 2) {
        let a = itfPatterns[Int(String(chars[i])) ?? 0]
        let b = itfPatterns[Int(String(chars[i + 1])) ?? 0]
        let ac = Array(a), bc = Array(b)
        for k in 0..<5 {
            bits += String(repeating: "1", count: ac[k] == "w" ? 3 : 1)
            bits += String(repeating: "0", count: bc[k] == "w" ? 3 : 1)
        }
    }
    bits += "1101" // stop
    return BitMatrix.from1DRuns(bitsToRuns(bits))
}

// Codabar
private let codabarPatterns: [Character: String] = [
    "0": "nnnnnww", "1": "nnnnwwn", "2": "nnnwnnw", "3": "wwnnnnn",
    "4": "nnwnnwn", "5": "wnnnnwn", "6": "nwnnnnw", "7": "nwnnwnn",
    "8": "nwwnnnn", "9": "wnnwnnn", "-": "nnnwwnn", "$": "nnwwnnn",
    ":": "wnnnwnw", "/": "wnwnnnw", ".": "wnwnwnn", "+": "nnwnwnw",
    "A": "nnwwnwn", "B": "nwnwnnw", "C": "nnnwnww", "D": "nnnwwwn"
]

private func encodeCodabar(_ input: String) throws -> BitMatrix {
    let upper = input.uppercased()
    let chars = Array(upper)
    guard chars.count >= 2 else {
        throw BarcodeEncodeError.invalid("Codabar needs start and stop characters.")
    }
    let hasGuards = codabarGuards.contains(chars[0]) && codabarGuards.contains(chars[chars.count - 1])
    let full = hasGuards ? upper : ("A" + upper + "A")
    var runs: [(Int, Bool)] = []
    for (idx, ch) in full.enumerated() {
        guard let pat = codabarPatterns[ch] else {
            throw BarcodeEncodeError.invalid("Codabar cannot encode '\(ch)'.")
        }
        for (k, c) in pat.enumerated() {
            runs.append((c == "w" ? 3 : 1, k % 2 == 0 || k == 7))
        }
        if idx < full.count - 1 {
            runs.append((1, false))
        }
    }
    return BitMatrix.from1DRuns(runs)
}

// ---- Pure-Swift Data Matrix ECC 200 (ASCII encoding) ----

private struct DMSymbolInfo {
    let cols: Int
    let rows: Int
    let dataRegionCols: Int
    let dataRegionRows: Int
    let dataCapacity: Int

    var symbolWidth: Int { cols + 2 * dataRegionCols }
    var symbolHeight: Int { rows + 2 * dataRegionRows }
    var dataWidth: Int { dataRegionCols * cols }
    var dataHeight: Int { dataRegionRows * rows }
}

private let dmSymbols: [DMSymbolInfo] = [
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 10, dataRegionRows: 10, dataCapacity: 3),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 12, dataRegionRows: 12, dataCapacity: 5),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 14, dataRegionRows: 14, dataCapacity: 8),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 16, dataRegionRows: 16, dataCapacity: 12),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 18, dataRegionRows: 18, dataCapacity: 18),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 20, dataRegionRows: 20, dataCapacity: 22),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 22, dataRegionRows: 22, dataCapacity: 30),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 24, dataRegionRows: 24, dataCapacity: 36),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 14, dataRegionRows: 14, dataCapacity: 8), // square placeholder override below
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 16, dataRegionRows: 16, dataCapacity: 12),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 18, dataRegionRows: 18, dataCapacity: 18),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 20, dataRegionRows: 20, dataCapacity: 22),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 22, dataRegionRows: 22, dataCapacity: 30),
    DMSymbolInfo(cols: 1, rows: 1, dataRegionCols: 24, dataRegionRows: 24, dataCapacity: 36),
    DMSymbolInfo(cols: 2, rows: 2, dataRegionCols: 18, dataRegionRows: 18, dataCapacity: 62),
    DMSymbolInfo(cols: 2, rows: 2, dataRegionCols: 20, dataRegionRows: 20, dataCapacity: 86),
    DMSymbolInfo(cols: 2, rows: 2, dataRegionCols: 22, dataRegionRows: 22, dataCapacity: 114),
    DMSymbolInfo(cols: 2, rows: 2, dataRegionCols: 24, dataRegionRows: 24, dataCapacity: 144),
    DMSymbolInfo(cols: 4, rows: 4, dataRegionCols: 14, dataRegionRows: 14, dataCapacity: 174),
    DMSymbolInfo(cols: 4, rows: 4, dataRegionCols: 16, dataRegionRows: 16, dataCapacity: 204),
    DMSymbolInfo(cols: 4, rows: 4, dataRegionCols: 18, dataRegionRows: 18, dataCapacity: 280),
    DMSymbolInfo(cols: 4, rows: 4, dataRegionCols: 20, dataRegionRows: 20, dataCapacity: 368),
    DMSymbolInfo(cols: 6, rows: 6, dataRegionCols: 18, dataRegionRows: 18, dataCapacity: 456),
    DMSymbolInfo(cols: 6, rows: 6, dataRegionCols: 20, dataRegionRows: 20, dataCapacity: 576),
    DMSymbolInfo(cols: 6, rows: 6, dataRegionCols: 22, dataRegionRows: 22, dataCapacity: 696)
]

// Single-region ECC200 symbol sizes (exact region dimensions & capacities)
private let dmSingleRegion: [(size: Int, capacity: Int)] = [
    (10, 3), (12, 5), (14, 8), (16, 12), (18, 18), (20, 22), (22, 30), (24, 36)
]

// Multi-region ECC200 symbols
private let dmMultiRegion: [(cols: Int, rows: Int, region: Int, capacity: Int)] = [
    (2, 2, 14, 62), (2, 2, 16, 86), (2, 2, 18, 114), (2, 2, 20, 144), (2, 2, 22, 174), (2, 2, 24, 204),
    (4, 4, 14, 280), (4, 4, 16, 368), (4, 4, 18, 456), (4, 4, 20, 576), (4, 4, 22, 696)
]

private func selectorAndCount(_ count: Int) -> (cols: Int, rows: Int, region: Int, capacity: Int, dataCodewords: Int, eccPerBlock: Int, blocks: Int)? {
    for s in dmSingleRegion {
        if count <= s.capacity {
            let dataCW = s.size * s.size / 8
            let ecc = (s.size == 10) ? 5 : (s.size == 12 ? 7 : (s.size == 14 ? 10 : (s.size == 16 ? 12 : (s.size == 18 ? 14 : (s.size == 20 ? 18 : (s.size == 22 ? 20 : 24))))))
            return (1, 1, s.size, s.size + 2, dataCW, ecc, 1)
        }
    }
    for m in dmMultiRegion {
        if count <= m.capacity {
            let dataCW = m.capacity
            let dataCWs = m.region * m.region / 8
            let eccPerBlock: Int
            let blocks: Int
            switch m.capacity {
            case 62: blocks = 1; eccPerBlock = 7
            case 86: blocks = 1; eccPerBlock = 10
            case 114: blocks = 1; eccPerBlock = 11
            case 144: blocks = 1; eccPerBlock = 12
            case 174: blocks = 1; eccPerBlock = 14
            case 204: blocks = 1; eccPerBlock = 18
            case 280: blocks = 2; eccPerBlock = 14
            case 368: blocks = 4; eccPerBlock = 16
            case 456: blocks = 4; eccPerBlock = 20
            case 576: blocks = 6; eccPerBlock = 22
            default: blocks = 6; eccPerBlock = 28
            }
            _ = dataCWs
            return (m.cols, m.rows, m.region, 0, dataCW, eccPerBlock, blocks)
        }
    }
    return nil
}

private let gfExp: [Int] = {
    var exp = [Int](repeating: 0, count: 510)
    var x = 1
    for i in 0..<255 {
        exp[i] = x
        x <<= 1
        if x & 0x100 != 0 { x ^= 0x12D } // 301
    }
    for i in 255..<510 { exp[i] = exp[i - 255] }
    return exp
}()

private let gfLog: [Int] = {
    var log = [Int](repeating: 0, count: 256)
    for i in 0..<255 { log[gfExp[i]] = i }
    return log
}()

private func gfMul(_ a: Int, _ b: Int) -> Int {
    if a == 0 || b == 0 { return 0 }
    return gfExp[gfLog[a] + gfLog[b]]
}

private func reedSolomonEncode(_ data: [Int], eccCount: Int) -> [Int] {
    // ECC200 generator polynomial: prod_{i=1..eccCount} (x - alpha^i), constant term last
    var gen = [1]
    for i in 1...eccCount {
        let root = gfExp[i]
        var next = [Int](repeating: 0, count: gen.count + 1)
        for j in 0..<gen.count {
            next[j] ^= gen[j]
            next[j + 1] ^= gfMul(gen[j], root)
        }
        gen = next
    }
    // Polynomial division: data*x^eccCount / gen
    var rem = data + [Int](repeating: 0, count: eccCount)
    for i in 0..<data.count {
        let coef = rem[i]
        if coef != 0 {
            for j in 0..<gen.count {
                rem[i + j] ^= gfMul(gen[j], coef)
            }
        }
    }
    return Array(rem.suffix(eccCount))
}

private func dmPlaceBits(data: [Int], dataWidth: Int, dataHeight: Int) -> [Bool] {
    var matrix = [Bool](repeating: false, count: dataWidth * dataHeight)
    var pos = 0
    func bitAt(_ idx: Int) -> Bool {
        guard idx < data.count * 8 else { return false }
        let byte = data[idx / 8]
        return ((byte >> (7 - (idx % 8))) & 1) == 1
    }
    func module(_ r0: Int, _ c0: Int, _ value: Bool) {
        var row = r0
        var col = c0
        if row < 0 { row += dataHeight; col += 4 - ((dataHeight + 4) % 8) }
        if col < 0 { col += dataWidth; row += 4 - ((dataWidth + 4) % 8) }
        matrix[row * dataWidth + col] = value
    }
    func utah(_ row: Int, _ col: Int) {
        module(row - 2, col - 2, bitAt(pos)); pos += 1
        module(row - 2, col - 1, bitAt(pos)); pos += 1
        module(row - 1, col - 2, bitAt(pos)); pos += 1
        module(row - 1, col - 1, bitAt(pos)); pos += 1
        module(row - 1, col,     bitAt(pos)); pos += 1
        module(row,     col - 2, bitAt(pos)); pos += 1
        module(row,     col - 1, bitAt(pos)); pos += 1
        module(row,     col,     bitAt(pos)); pos += 1
    }
    func corner1() {
        module(dataHeight - 1, 0, bitAt(pos)); pos += 1
        module(dataHeight - 1, 1, bitAt(pos)); pos += 1
        module(dataHeight - 1, 2, bitAt(pos)); pos += 1
        module(0, dataWidth - 2, bitAt(pos)); pos += 1
        module(0, dataWidth - 1, bitAt(pos)); pos += 1
        module(1, dataWidth - 1, bitAt(pos)); pos += 1
        module(2, dataWidth - 1, bitAt(pos)); pos += 1
        module(3, dataWidth - 1, bitAt(pos)); pos += 1
    }
    func corner2() {
        module(dataHeight - 3, 0, bitAt(pos)); pos += 1
        module(dataHeight - 2, 0, bitAt(pos)); pos += 1
        module(dataHeight - 1, 0, bitAt(pos)); pos += 1
        module(0, dataWidth - 4, bitAt(pos)); pos += 1
        module(0, dataWidth - 3, bitAt(pos)); pos += 1
        module(0, dataWidth - 2, bitAt(pos)); pos += 1
        module(0, dataWidth - 1, bitAt(pos)); pos += 1
    }
    func corner3() {
        module(dataHeight - 3, 0, bitAt(pos)); pos += 1
        module(dataHeight - 2, 0, bitAt(pos)); pos += 1
        module(dataHeight - 1, 0, bitAt(pos)); pos += 1
        module(0, dataWidth - 2, bitAt(pos)); pos += 1
        module(0, dataWidth - 1, bitAt(pos)); pos += 1
        module(1, dataWidth - 1, bitAt(pos)); pos += 1
        module(2, dataWidth - 1, bitAt(pos)); pos += 1
        module(3, dataWidth - 1, bitAt(pos)); pos += 1
    }
    func corner4() {
        module(dataHeight - 1, 0, bitAt(pos)); pos += 1
        module(dataHeight - 1, dataWidth - 1, bitAt(pos)); pos += 1
        module(0, dataWidth - 3, bitAt(pos)); pos += 1
        module(0, dataWidth - 2, bitAt(pos)); pos += 1
        module(0, dataWidth - 1, bitAt(pos)); pos += 1
        module(1, dataWidth - 3, bitAt(pos)); pos += 1
        module(1, dataWidth - 2, bitAt(pos)); pos += 1
        module(1, dataWidth - 1, bitAt(pos)); pos += 1
    }

    var row = 4
    var col = 0
    repeat {
        if row == dataHeight && col == 0 { corner1() }
        if row == dataHeight - 2 && col == 0 && dataWidth % 4 != 0 { corner2() }
        if row == dataHeight - 2 && col == 0 && dataWidth % 8 == 4 { corner3() }
        if row == dataHeight + 4 && col == 2 && dataWidth % 8 == 0 { corner4() }
        repeat {
            if row < dataHeight && col >= 0 && !matrix[row * dataWidth + col] {
                utah(row, col)
            }
            row -= 2
            col += 2
        } while row >= 0 && col < dataWidth
        row += 1
        col += 3
        repeat {
            if row >= 0 && col < dataWidth && !matrix[row * dataWidth + col] {
                utah(row, col)
            }
            row += 2
            col -= 2
        } while row < dataHeight && col >= 0
        row += 3
        col += 1
    } while row < dataHeight || col < dataWidth
    return matrix
}

private func encodeDataMatrixSymbol(input: String, gs1: Bool) throws -> BitMatrix {
    var data: [Int] = []
    if gs1 {
        data.append(232) // FNC1
        var i = 0
        let scalars = Array(input.unicodeScalars)
        while i < scalars.count {
            let v = scalars[i].value
            if v >= 48 && v <= 57, i + 1 < scalars.count, scalars[i + 1].value >= 48 && scalars[i + 1].value <= 57 {
                data.append(130 + Int(v - 48) * 10 + Int(scalars[i + 1].value - 48))
                i += 2
            } else if v == 0x1D {
                data.append(232)
                i += 1
            } else if v >= 32 && v <= 127 {
                data.append(Int(v) + 1)
                i += 1
            } else if v >= 128 && v <= 255 {
                data.append(235) // upper shift
                data.append(Int(v - 128) + 1)
                i += 1
            } else {
                throw BarcodeEncodeError.invalid("Data Matrix GS1 takes ASCII characters only.")
            }
        }
    } else {
        // ASCII encodation for printable ASCII; Base256 for non-ASCII
        let scalars = Array(input.unicodeScalars)
        let hasNonASCII = scalars.contains { $0.value < 32 || $0.value > 126 }
        if !hasNonASCII {
            var i = 0
            while i < scalars.count {
                let v = Int(scalars[i].value)
                if v >= 48 && v <= 57, i + 1 < scalars.count, scalars[i + 1].value >= 48 && scalars[i + 1].value <= 57 {
                    data.append(130 + (v - 48) * 10 + Int(scalars[i + 1].value - 48))
                    i += 2
                } else {
                    data.append(v + 1)
                    i += 1
                }
            }
        } else {
            let bytes = Array(input.utf8)
            data.append(231) // Base 256 latch
            var pos = data.count // 1-based for first base256 byte
            func addB256(_ raw: Int) {
                let r = (raw + ((149 * pos) % 255) + 1) % 256
                data.append(r)
                pos += 1
            }
            if bytes.count <= 249 {
                addB256(bytes.count)
            } else {
                addB256(bytes.count / 250 + 249)
                addB256(bytes.count % 250)
            }
            for b in bytes { addB256(Int(b)) }
        }
    }

    guard let sym = selectorAndCount(data.count) else {
        throw BarcodeEncodeError.invalid("The content is too long for Data Matrix. Shorten it.")
    }
    let totalCW: Int
    if sym.cols == 1 && sym.rows == 1 {
        totalCW = (sym.region * sym.region) / 8
    } else {
        let dataPerRegion = (sym.region * sym.region) / 8
        // Actual data codewords = capacity + eccPerBlock * blocks
        totalCW = sym.dataCodewords + sym.eccPerBlock * sym.blocks
        _ = dataPerRegion
    }
    let dataCapacity = totalCW - sym.eccPerBlock * sym.blocks
    if data.count + 1 <= dataCapacity {
        data.append(129) // Pad
    }
    while data.count < dataCapacity {
        let r = 129 + (((149 * (data.count + 1)) % 253) + 1)
        data.append(r <= 254 ? r : r - 254)
    }
    // Reed-Solomon interleaving
    let dcPerBlock = dataCapacity / sym.blocks
    var blocks: [[Int]] = []
    for b in 0..<sym.blocks {
        blocks.append(Array(data[(b * dcPerBlock)..<((b + 1) * dcPerBlock)]))
    }
    let eccBlocks = blocks.map { reedSolomonEncode($0, eccCount: sym.eccPerBlock) }
    var interleaved: [Int] = []
    for i in 0..<dcPerBlock {
        for b in 0..<sym.blocks { interleaved.append(blocks[b][i]) }
    }
    for i in 0..<sym.eccPerBlock {
        for b in 0..<sym.blocks { interleaved.append(eccBlocks[b][i]) }
    }

    let dataW = sym.cols * sym.region
    let dataH = sym.rows * sym.region
    let placed = dmPlaceBits(data: interleaved, dataWidth: dataW, dataHeight: dataH)
    let totalW = dataW + 2 * sym.cols
    let totalH = dataH + 2 * sym.rows
    let regionW = sym.region + 2
    let regionH = sym.region + 2
    var matrix = BitMatrix(width: totalW, height: totalH)
    for y in 0..<totalH {
        for x in 0..<totalW {
            let rx = x % regionW
            let ry = y % regionH
            let dark: Bool
            if rx == 0 || ry == regionH - 1 {
                dark = true
            } else if ry == 0 {
                dark = (x % 2 == 0)
            } else if rx == regionW - 1 {
                dark = (y % 2 == 1)
            } else {
                let dx = (x / regionW) * sym.region + (rx - 1)
                let dy = (y / regionH) * sym.region + (ry - 1)
                dark = placed[dy * dataW + dx]
            }
            if dark { matrix.set(x, y, true) }
        }
    }
    return matrix
}

// ---- UIImage / CGImage Rasterization & Vision Barcode Scanning ----

public func renderBarcodeUIImage(
    matrix: BitMatrix,
    layout: BarcodeLayout,
    export: ExportSize,
    foreground: UIColor,
    background: UIColor?,
    text: String?
) -> UIImage? {
    let w = export.width
    let h = export.height
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1.0
    format.opaque = background != nil
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format)
    return renderer.image { ctx in
        let cg = ctx.cgContext
        if let bg = background {
            bg.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        } else {
            cg.clear(CGRect(x: 0, y: 0, width: w, height: h))
        }
        foreground.setFill()
        let s = export.scale
        let oneD = matrix.height == 1
        let rowSpan = oneD ? layout.barRows : 1
        for y in 0..<matrix.height {
            let my = oneD ? 0 : y
            for x in 0..<matrix.width {
                if !matrix.get(x, my) { continue }
                let rect = CGRect(
                    x: (x + layout.qx) * s + export.padX,
                    y: (y + layout.qy) * s + export.padY,
                    width: s,
                    height: rowSpan * s
                )
                cg.fill(rect)
            }
        }
        if let text = text, layout.textRows > 0 {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 10 * CGFloat(max(1, s / 2)), weight: .regular),
                .foregroundColor: foreground
            ]
            let ns = text as NSString
            let size = ns.size(withAttributes: attrs)
            let tx = max(0, (CGFloat(layout.cols * s + 2 * export.padX) - size.width) / 2)
            let ty = CGFloat((layout.qy + layout.barRows) * s + export.padY) + 2
            ns.draw(at: CGPoint(x: tx, y: ty), withAttributes: attrs)
        }
    }
}

public func detectBarcodes(in image: UIImage) -> [ScanHit] {
    guard let cgImage = image.cgImage else { return [] }
    let request = VNDetectBarcodesRequest()
    request.usesCPUOnly = false
    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    do {
        try handler.perform([request])
    } catch {
        return []
    }
    let results = request.results ?? []
    var hits: [ScanHit] = []
    for obs in results {
        guard let payload = obs.payloadStringValue else { continue }
        let sym = obs.symbology
        let fmt = visionSymbologyName(sym)
        hits.append(ScanHit(format: fmt, text: payload, ecLevel: nil))
    }
    return hits
}

private func visionSymbologyName(_ sym: VNBarcodeSymbology) -> String {
    switch sym {
    case .qr: return "QR"
    case .dataMatrix: return "DATA_MATRIX"
    case .aztec: return "AZTEC"
    case .pdf417: return "PDF_417"
    case .code128: return "CODE_128"
    case .code39: return "CODE_39"
    case .code93: return "CODE_93"
    case .ean13: return "EAN_13"
    case .ean8: return "EAN_8"
    case .upce: return "UPC_E"
    case .i2of5: return "ITF"
    case .codabar: return "CODABAR"
    default: return sym.rawValue
    }
}
