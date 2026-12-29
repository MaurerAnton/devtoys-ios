// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import zlib

public let maxZipBytes = 16 * 1024 * 1024

public enum ZipFormat: String, CaseIterable, Sendable {
    case gzip = "GZIP"
    case zlib = "ZLIB"
    case deflate = "DEFLATE"

    public var label: String {
        switch self {
        case .gzip: return "GZip"
        case .zlib: return "Zlib"
        case .deflate: return "Deflate"
        }
    }

    public var ext: String {
        switch self {
        case .gzip: return "gz"
        case .zlib: return "zz"
        case .deflate: return "deflate"
        }
    }
}

public func compressData(_ data: [UInt8], format: ZipFormat) throws -> [UInt8] {
    let windowBits: Int32
    switch format {
    case .gzip: windowBits = 15 + 16
    case .zlib: windowBits = 15
    case .deflate: windowBits = -15
    }

    var stream = z_stream()
    let initStatus = deflateInit2_(
        &stream,
        Z_DEFAULT_COMPRESSION,
        Z_DEFLATED,
        windowBits,
        8,
        Z_DEFAULT_STRATEGY,
        ZLIB_VERSION,
        Int32(MemoryLayout<z_stream>.size)
    )
    guard initStatus == Z_OK else {
        throw ToolError("Could not initialize compressor (\(initStatus)).")
    }
    defer { deflateEnd(&stream) }

    var out = [UInt8](repeating: 0, count: max(deflateBound(&stream, UInt(data.count)), 256))
    var status: Int32 = Z_OK
    data.withUnsafeBufferPointer { inBuf in
        out.withUnsafeMutableBufferPointer { outBuf in
            stream.next_in = UnsafeMutablePointer(mutating: inBuf.baseAddress)
            stream.avail_in = uInt(data.count)
            stream.next_out = outBuf.baseAddress
            stream.avail_out = uInt(outBuf.count)
            status = deflate(&stream, Z_FINISH)
        }
    }
    guard status == Z_STREAM_END else {
        throw ToolError("Compression failed (\(status)).")
    }
    return Array(out.prefix(Int(stream.total_out)))
}

public func detectZipFormat(_ data: [UInt8]) -> ZipFormat {
    if data.count >= 2 {
        let b0 = Int(data[0])
        let b1 = Int(data[1])
        if b0 == 0x1F && b1 == 0x8B { return .gzip }
        if (b0 & 0x0F) == 8 && ((b0 << 8) | b1) % 31 == 0 { return .zlib }
    }
    return .deflate
}

public func decompressData(_ data: [UInt8], maxBytes: Int = maxZipBytes) throws -> (ZipFormat, [UInt8]) {
    let format = detectZipFormat(data)
    let windowBits: Int32
    switch format {
    case .gzip: windowBits = 15 + 16
    case .zlib: windowBits = 15
    case .deflate: windowBits = -15
    }

    var stream = z_stream()
    let initStatus = inflateInit2_(
        &stream,
        windowBits,
        ZLIB_VERSION,
        Int32(MemoryLayout<z_stream>.size)
    )
    guard initStatus == Z_OK else {
        throw ToolError("This is not valid \(format.label) data, or it is incomplete. Check that the whole input was copied.")
    }
    defer { inflateEnd(&stream) }

    var output: [UInt8] = []
    let chunkSize = 8192
    var chunk = [UInt8](repeating: 0, count: chunkSize)
    var status: Int32 = Z_OK
    let input = format == .deflate ? (data + [0]) : data

    try input.withUnsafeBufferPointer { inBuf in
        stream.next_in = UnsafeMutablePointer(mutating: inBuf.baseAddress)
        stream.avail_in = uInt(input.count)
        while true {
            try chunk.withUnsafeMutableBufferPointer { outBuf in
                stream.next_out = outBuf.baseAddress
                stream.avail_out = uInt(chunkSize)
                status = inflate(&stream, Z_NO_FLUSH)
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    if output.count + produced > maxBytes {
                        throw ToolError("The decompressed data is larger than \(maxBytes / 1024 / 1024) MB.")
                    }
                    output.append(contentsOf: chunk[0..<produced])
                }
            }
            if status == Z_STREAM_END {
                return
            }
            if status != Z_OK {
                throw ToolError("This is not valid \(format.label) data, or it is incomplete. Check that the whole input was copied.")
            }
            if stream.avail_in == 0 && stream.avail_out == uInt(chunkSize) {
                throw ToolError("This is not valid \(format.label) data, or it is incomplete. Check that the whole input was copied.")
            }
        }
    }
    return (format, output)
}

public func parseBinaryText(_ text: String) throws -> [UInt8] {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let marked = trimmed.contains(":") || trimmed.contains(",") || trimmed.contains("\\") ||
        trimmed.lowercased().hasPrefix("0x")
    let regex = try NSRegularExpression(pattern: #"0[xX]|\\x|[\s:,{}]"#)
    let ns = trimmed as NSString
    let digits = regex.stringByReplacingMatches(in: trimmed, range: NSRange(location: 0, length: ns.length), withTemplate: "")
    if (marked || digits.count % 2 == 0) && !digits.isEmpty && digits.allSatisfy({ isHexDigit($0) }) {
        return try hexDecodeBytes(trimmed)
    }
    return try base64DecodeBytes(trimmed)
}

public func unpackedName(_ packed: String?, fallback: String) -> String {
    guard let packed = packed, let dot = packed.lastIndex(of: ".") else {
        return fallback
    }
    let base = String(packed[..<dot])
    let ext = String(packed[packed.index(after: dot)...]).lowercased()
    switch ext {
    case "gz", "gzip", "z", "zz", "deflate":
        return base.isEmpty ? fallback : base
    case "tgz":
        return (base.isEmpty ? "archive" : base) + ".tar"
    default:
        return fallback
    }
}

public struct GzipTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "gzip",
        title: "GZip / Deflate",
        description: "Compress and decompress GZip, Zlib, Deflate",
        sfSymbol: "archivebox",
        category: .encodersDecoders,
        keywords: ["gzip", "zlib", "deflate", "inflate", "compress", "decompress", "gz"],
        accepts: [.file],
        fileTypes: ["gz", "gzip", "tgz", "z"]
    )
    public init() {}
}
