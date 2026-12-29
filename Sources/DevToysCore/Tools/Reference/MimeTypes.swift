// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct MimeTypeEntry: Equatable, Sendable {
    public let type: String
    public let extensions: [String]

    public init(type: String, extensions: String = "") {
        self.type = type
        self.extensions = extensions.split(separator: " ").map(String.init)
    }
}

public let mimeTypeTable: [MimeTypeEntry] = [
    MimeTypeEntry(type: "text/plain", extensions: "txt text log conf ini"),
    MimeTypeEntry(type: "text/html", extensions: "html htm"),
    MimeTypeEntry(type: "text/css", extensions: "css"),
    MimeTypeEntry(type: "text/javascript", extensions: "js mjs cjs"),
    MimeTypeEntry(type: "text/csv", extensions: "csv"),
    MimeTypeEntry(type: "text/tab-separated-values", extensions: "tsv"),
    MimeTypeEntry(type: "text/markdown", extensions: "md markdown"),
    MimeTypeEntry(type: "text/calendar", extensions: "ics"),
    MimeTypeEntry(type: "text/vcard", extensions: "vcf"),
    MimeTypeEntry(type: "text/vtt", extensions: "vtt"),
    MimeTypeEntry(type: "text/x-python", extensions: "py"),
    MimeTypeEntry(type: "text/x-java-source", extensions: "java"),
    MimeTypeEntry(type: "text/x-kotlin", extensions: "kt kts"),
    MimeTypeEntry(type: "text/x-c", extensions: "c h"),
    MimeTypeEntry(type: "text/x-c++", extensions: "cpp cc cxx hpp"),
    MimeTypeEntry(type: "application/x-ruby", extensions: "rb"),
    MimeTypeEntry(type: "text/x-diff", extensions: "diff patch"),
    MimeTypeEntry(type: "text/event-stream"),
    MimeTypeEntry(type: "application/json", extensions: "json"),
    MimeTypeEntry(type: "application/ld+json", extensions: "jsonld"),
    MimeTypeEntry(type: "application/geo+json", extensions: "geojson"),
    MimeTypeEntry(type: "application/manifest+json", extensions: "webmanifest"),
    MimeTypeEntry(type: "application/x-ndjson", extensions: "ndjson jsonl"),
    MimeTypeEntry(type: "application/x-ipynb+json", extensions: "ipynb"),
    MimeTypeEntry(type: "application/xml", extensions: "xml xsd xsl"),
    MimeTypeEntry(type: "application/xhtml+xml", extensions: "xhtml"),
    MimeTypeEntry(type: "application/atom+xml", extensions: "atom"),
    MimeTypeEntry(type: "application/rss+xml", extensions: "rss"),
    MimeTypeEntry(type: "application/yaml", extensions: "yaml yml"),
    MimeTypeEntry(type: "application/toml", extensions: "toml"),
    MimeTypeEntry(type: "application/sql", extensions: "sql"),
    MimeTypeEntry(type: "application/x-www-form-urlencoded"),
    MimeTypeEntry(type: "multipart/form-data"),
    MimeTypeEntry(type: "multipart/byteranges"),
    MimeTypeEntry(type: "application/octet-stream", extensions: "bin"),
    MimeTypeEntry(type: "application/pdf", extensions: "pdf"),
    MimeTypeEntry(type: "application/rtf", extensions: "rtf"),
    MimeTypeEntry(type: "application/epub+zip", extensions: "epub"),
    MimeTypeEntry(type: "application/postscript", extensions: "ps eps ai"),
    MimeTypeEntry(type: "application/x-tex", extensions: "tex"),
    MimeTypeEntry(type: "application/x-latex", extensions: "latex"),
    MimeTypeEntry(type: "application/msword", extensions: "doc"),
    MimeTypeEntry(type: "application/vnd.openxmlformats-officedocument.wordprocessingml.document", extensions: "docx"),
    MimeTypeEntry(type: "application/vnd.ms-excel", extensions: "xls"),
    MimeTypeEntry(type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", extensions: "xlsx"),
    MimeTypeEntry(type: "application/vnd.ms-powerpoint", extensions: "ppt"),
    MimeTypeEntry(type: "application/vnd.openxmlformats-officedocument.presentationml.presentation", extensions: "pptx"),
    MimeTypeEntry(type: "application/vnd.oasis.opendocument.text", extensions: "odt"),
    MimeTypeEntry(type: "application/vnd.oasis.opendocument.spreadsheet", extensions: "ods"),
    MimeTypeEntry(type: "application/vnd.oasis.opendocument.presentation", extensions: "odp"),
    MimeTypeEntry(type: "application/vnd.oasis.opendocument.graphics", extensions: "odg"),
    MimeTypeEntry(type: "application/vnd.visio", extensions: "vsd"),
    MimeTypeEntry(type: "application/vnd.ms-outlook", extensions: "msg"),
    MimeTypeEntry(type: "message/rfc822", extensions: "eml mht"),
    MimeTypeEntry(type: "application/mbox", extensions: "mbox"),
    MimeTypeEntry(type: "application/zip", extensions: "zip"),
    MimeTypeEntry(type: "application/gzip", extensions: "gz tgz"),
    MimeTypeEntry(type: "application/x-tar", extensions: "tar"),
    MimeTypeEntry(type: "application/x-bzip2", extensions: "bz2"),
    MimeTypeEntry(type: "application/x-xz", extensions: "xz"),
    MimeTypeEntry(type: "application/zstd", extensions: "zst"),
    MimeTypeEntry(type: "application/x-lz4", extensions: "lz4"),
    MimeTypeEntry(type: "application/x-7z-compressed", extensions: "7z"),
    MimeTypeEntry(type: "application/vnd.rar", extensions: "rar"),
    MimeTypeEntry(type: "application/vnd.ms-cab-compressed", extensions: "cab"),
    MimeTypeEntry(type: "application/x-iso9660-image", extensions: "iso"),
    MimeTypeEntry(type: "application/x-apple-diskimage", extensions: "dmg"),
    MimeTypeEntry(type: "application/java-archive", extensions: "jar war ear"),
    MimeTypeEntry(type: "application/java-vm", extensions: "class"),
    MimeTypeEntry(type: "application/x-java-keystore", extensions: "jks"),
    MimeTypeEntry(type: "application/vnd.android.package-archive", extensions: "apk"),
    MimeTypeEntry(type: "application/vnd.apple.pkpass", extensions: "pkpass"),
    MimeTypeEntry(type: "application/vnd.microsoft.portable-executable", extensions: "exe dll"),
    MimeTypeEntry(type: "application/x-msi", extensions: "msi"),
    MimeTypeEntry(type: "application/x-debian-package", extensions: "deb"),
    MimeTypeEntry(type: "application/x-rpm", extensions: "rpm"),
    MimeTypeEntry(type: "application/x-sh", extensions: "sh bash"),
    MimeTypeEntry(type: "application/x-perl", extensions: "pl pm"),
    MimeTypeEntry(type: "application/x-sharedlib", extensions: "so"),
    MimeTypeEntry(type: "application/wasm", extensions: "wasm"),
    MimeTypeEntry(type: "application/vnd.sqlite3", extensions: "sqlite sqlite3 db"),
    MimeTypeEntry(type: "application/x-bittorrent", extensions: "torrent"),
    MimeTypeEntry(type: "application/vnd.apple.mpegurl", extensions: "m3u8"),
    MimeTypeEntry(type: "application/dash+xml", extensions: "mpd"),
    MimeTypeEntry(type: "application/vnd.google-earth.kml+xml", extensions: "kml"),
    MimeTypeEntry(type: "application/vnd.google-earth.kmz", extensions: "kmz"),
    MimeTypeEntry(type: "application/gpx+xml", extensions: "gpx"),
    MimeTypeEntry(type: "application/ogg", extensions: "ogx"),
    MimeTypeEntry(type: "application/pkix-cert", extensions: "cer"),
    MimeTypeEntry(type: "application/x-x509-ca-cert", extensions: "crt der"),
    MimeTypeEntry(type: "application/x-pem-file", extensions: "pem"),
    MimeTypeEntry(type: "application/x-pkcs12", extensions: "p12 pfx"),
    MimeTypeEntry(type: "application/pkcs10", extensions: "csr p10"),
    MimeTypeEntry(type: "application/pkcs8", extensions: "p8"),
    MimeTypeEntry(type: "application/x-pkcs7-certificates", extensions: "p7b"),
    MimeTypeEntry(type: "application/pkix-crl", extensions: "crl"),
    MimeTypeEntry(type: "application/pgp-signature", extensions: "sig"),
    MimeTypeEntry(type: "application/pgp-encrypted", extensions: "pgp gpg"),
    MimeTypeEntry(type: "application/vnd.ms-fontobject", extensions: "eot"),
    MimeTypeEntry(type: "font/woff", extensions: "woff"),
    MimeTypeEntry(type: "font/woff2", extensions: "woff2"),
    MimeTypeEntry(type: "font/ttf", extensions: "ttf"),
    MimeTypeEntry(type: "font/otf", extensions: "otf"),
    MimeTypeEntry(type: "font/collection", extensions: "ttc"),
    MimeTypeEntry(type: "image/png", extensions: "png"),
    MimeTypeEntry(type: "image/apng", extensions: "apng"),
    MimeTypeEntry(type: "image/jpeg", extensions: "jpg jpeg jpe jfif"),
    MimeTypeEntry(type: "image/gif", extensions: "gif"),
    MimeTypeEntry(type: "image/webp", extensions: "webp"),
    MimeTypeEntry(type: "image/avif", extensions: "avif"),
    MimeTypeEntry(type: "image/heic", extensions: "heic"),
    MimeTypeEntry(type: "image/heif", extensions: "heif"),
    MimeTypeEntry(type: "image/jxl", extensions: "jxl"),
    MimeTypeEntry(type: "image/svg+xml", extensions: "svg svgz"),
    MimeTypeEntry(type: "image/bmp", extensions: "bmp"),
    MimeTypeEntry(type: "image/vnd.microsoft.icon", extensions: "ico"),
    MimeTypeEntry(type: "image/tiff", extensions: "tif tiff"),
    MimeTypeEntry(type: "image/x-adobe-dng", extensions: "dng"),
    MimeTypeEntry(type: "image/vnd.adobe.photoshop", extensions: "psd"),
    MimeTypeEntry(type: "audio/mpeg", extensions: "mp3"),
    MimeTypeEntry(type: "audio/aac", extensions: "aac"),
    MimeTypeEntry(type: "audio/mp4", extensions: "m4a"),
    MimeTypeEntry(type: "audio/ogg", extensions: "ogg oga"),
    MimeTypeEntry(type: "audio/opus", extensions: "opus"),
    MimeTypeEntry(type: "audio/wav", extensions: "wav"),
    MimeTypeEntry(type: "audio/flac", extensions: "flac"),
    MimeTypeEntry(type: "audio/webm", extensions: "weba"),
    MimeTypeEntry(type: "audio/midi", extensions: "mid midi"),
    MimeTypeEntry(type: "audio/amr", extensions: "amr"),
    MimeTypeEntry(type: "audio/x-matroska", extensions: "mka"),
    MimeTypeEntry(type: "video/mp4", extensions: "mp4 m4v"),
    MimeTypeEntry(type: "video/webm", extensions: "webm"),
    MimeTypeEntry(type: "video/ogg", extensions: "ogv"),
    MimeTypeEntry(type: "video/quicktime", extensions: "mov"),
    MimeTypeEntry(type: "video/x-matroska", extensions: "mkv"),
    MimeTypeEntry(type: "video/x-msvideo", extensions: "avi"),
    MimeTypeEntry(type: "video/mpeg", extensions: "mpeg mpg"),
    MimeTypeEntry(type: "video/mp2t", extensions: "ts m2ts"),
    MimeTypeEntry(type: "video/3gpp", extensions: "3gp"),
    MimeTypeEntry(type: "video/x-flv", extensions: "flv"),
    MimeTypeEntry(type: "video/x-ms-wmv", extensions: "wmv"),
    MimeTypeEntry(type: "model/gltf+json", extensions: "gltf"),
    MimeTypeEntry(type: "model/gltf-binary", extensions: "glb"),
    MimeTypeEntry(type: "model/stl", extensions: "stl"),
    MimeTypeEntry(type: "model/obj", extensions: "obj")
]

public func mimeQuery(_ query: String) -> String {
    var q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if q.hasPrefix("content-type:") { q = String(q.dropFirst(13)) }
    if let semi = q.firstIndex(of: ";") { q = String(q[..<semi]) }
    q = q.trimmingCharacters(in: .whitespacesAndNewlines)
    if q.hasPrefix("*") { q.removeFirst() }
    if q.hasSuffix("*") { q.removeLast() }
    return q
}

public func lookupMime(_ query: String) -> [MimeTypeEntry] {
    let q = mimeQuery(query)
    if q.isEmpty { return mimeTypeTable }
    let ext = q.contains("/") ? "" : (q.split(separator: ".").last.map(String.init) ?? q)
    return mimeTypeTable
        .filter { t in t.type.contains(q) || (!ext.isEmpty && t.extensions.contains(where: { $0.hasPrefix(ext) })) }
        .sorted { lhs, rhs in
            let lExact = lhs.extensions.contains(ext)
            let rExact = rhs.extensions.contains(ext)
            if lExact != rExact { return lExact && !rExact }
            return false
        }
}

public struct FileSignature: Sendable {
    public let label: String
    public let parts: [(Int, [UInt8])]

    public init(_ label: String, _ parts: (Int, [UInt8])...) {
        self.label = label
        self.parts = parts
    }
}

private func hexBytes(_ s: String) -> [UInt8] {
    var out: [UInt8] = []
    let chars = Array(s)
    for i in stride(from: 0, to: chars.count, by: 2) {
        let pair = String(chars[i..<min(i + 2, chars.count)])
        if let b = UInt8(pair, radix: 16) { out.append(b) }
    }
    return out
}

private func asciiBytes(_ s: String) -> [UInt8] {
    Array(s.utf8)
}

public let fileSignatures: [FileSignature] = [
    FileSignature("PNG image (image/png)", (0, hexBytes("89504E470D0A1A0A"))),
    FileSignature("JPEG image (image/jpeg)", (0, hexBytes("FFD8FF"))),
    FileSignature("GIF image (image/gif)", (0, asciiBytes("GIF8"))),
    FileSignature("WebP image (image/webp)", (0, asciiBytes("RIFF")), (8, asciiBytes("WEBP"))),
    FileSignature("WAV audio (audio/wav)", (0, asciiBytes("RIFF")), (8, asciiBytes("WAVE"))),
    FileSignature("AVI video (video/x-msvideo)", (0, asciiBytes("RIFF")), (8, asciiBytes("AVI "))),
    FileSignature("AVIF image (image/avif)", (4, asciiBytes("ftypavif"))),
    FileSignature("Animated AVIF image (image/avif)", (4, asciiBytes("ftypavis"))),
    FileSignature("HEIC image (image/heic)", (4, asciiBytes("ftypheic"))),
    FileSignature("HEIC image (image/heic)", (4, asciiBytes("ftypheix"))),
    FileSignature("HEIC image sequence (image/heic-sequence)", (4, asciiBytes("ftyphevc"))),
    FileSignature("HEIC image sequence (image/heic-sequence)", (4, asciiBytes("ftyphevx"))),
    FileSignature("HEIF image (image/heif)", (4, asciiBytes("ftypmif1"))),
    FileSignature("HEIF image sequence (image/heif-sequence)", (4, asciiBytes("ftypmsf1"))),
    FileSignature("QuickTime video (video/quicktime)", (4, asciiBytes("ftypqt  "))),
    FileSignature("M4A audio (audio/mp4)", (4, asciiBytes("ftypM4A "))),
    FileSignature("MP4 / ISO media (video/mp4)", (4, asciiBytes("ftyp"))),
    FileSignature("JPEG XL image (image/jxl)", (0, hexBytes("FF0A"))),
    FileSignature("JPEG XL image (image/jxl)", (0, hexBytes("0000000C4A584C20"))),
    FileSignature("PDF document (application/pdf)", (0, asciiBytes("%PDF-"))),
    FileSignature("SQLite database (application/vnd.sqlite3)", (0, asciiBytes("SQLite format 3"))),
    FileSignature("ZIP archive: also docx, xlsx, jar, apk, epub (application/zip)", (0, hexBytes("504B0304"))),
    FileSignature("Empty ZIP archive (application/zip)", (0, hexBytes("504B0506"))),
    FileSignature("Legacy Office document (doc, xls, ppt, msg) or MSI installer", (0, hexBytes("D0CF11E0A1B11AE1"))),
    FileSignature("gzip (application/gzip)", (0, hexBytes("1F8B"))),
    FileSignature("bzip2 (application/x-bzip2)", (0, asciiBytes("BZh"))),
    FileSignature("xz (application/x-xz)", (0, hexBytes("FD377A585A00"))),
    FileSignature("Zstandard (application/zstd)", (0, hexBytes("28B52FFD"))),
    FileSignature("LZ4 (application/x-lz4)", (0, hexBytes("04224D18"))),
    FileSignature("7-Zip archive (application/x-7z-compressed)", (0, hexBytes("377ABCAF271C"))),
    FileSignature("RAR archive (application/vnd.rar)", (0, asciiBytes("Rar!"))),
    FileSignature("Cabinet archive (application/vnd.ms-cab-compressed)", (0, asciiBytes("MSCF"))),
    FileSignature("ar archive or .deb package", (0, asciiBytes("!<arch>"))),
    FileSignature("RPM package (application/x-rpm)", (0, hexBytes("EDABEEDB"))),
    FileSignature("ELF executable or shared library", (0, hexBytes("7F454C46"))),
    FileSignature("Mach-O 64-bit binary", (0, hexBytes("CFFAEDFE"))),
    FileSignature("Java class or Mach-O universal binary", (0, hexBytes("CAFEBABE"))),
    FileSignature("Android DEX bytecode", (0, asciiBytes("dex\n"))),
    FileSignature("Java KeyStore (JKS)", (0, hexBytes("FEEDFEED"))),
    FileSignature("WebAssembly module (application/wasm)", (0, hexBytes("0061736D"))),
    FileSignature("Ogg container (audio/ogg)", (0, asciiBytes("OggS"))),
    FileSignature("FLAC audio (audio/flac)", (0, asciiBytes("fLaC"))),
    FileSignature("MP3 audio with ID3 tag (audio/mpeg)", (0, asciiBytes("ID3"))),
    FileSignature("MP3 audio (audio/mpeg)", (0, hexBytes("FFFB"))),
    FileSignature("MP3 audio (audio/mpeg)", (0, hexBytes("FFFA"))),
    FileSignature("MP3 audio (audio/mpeg)", (0, hexBytes("FFF3"))),
    FileSignature("MP3 audio (audio/mpeg)", (0, hexBytes("FFF2"))),
    FileSignature("MP3 audio (audio/mpeg)", (0, hexBytes("FFE3"))),
    FileSignature("MP3 audio (audio/mpeg)", (0, hexBytes("FFE2"))),
    FileSignature("MIDI audio (audio/midi)", (0, asciiBytes("MThd"))),
    FileSignature("Matroska / WebM (video/x-matroska)", (0, hexBytes("1A45DFA3"))),
    FileSignature("Photoshop image (image/vnd.adobe.photoshop)", (0, asciiBytes("8BPS"))),
    FileSignature("TIFF image, little-endian (image/tiff)", (0, hexBytes("49492A00"))),
    FileSignature("TIFF image, big-endian (image/tiff)", (0, hexBytes("4D4D002A"))),
    FileSignature("ICO icon (image/vnd.microsoft.icon)", (0, hexBytes("00000100"))),
    FileSignature("WOFF font (font/woff)", (0, asciiBytes("wOFF"))),
    FileSignature("WOFF2 font (font/woff2)", (0, asciiBytes("wOF2"))),
    FileSignature("OpenType font (font/otf)", (0, asciiBytes("OTTO"))),
    FileSignature("TrueType font (font/ttf)", (0, hexBytes("0001000000"))),
    FileSignature("pcap capture", (0, hexBytes("D4C3B2A1"))),
    FileSignature("pcap capture", (0, hexBytes("A1B2C3D4"))),
    FileSignature("pcapng capture", (0, hexBytes("0A0D0D0A"))),
    FileSignature("PEM text (certificate or key)", (0, asciiBytes("-----BEGIN"))),
    FileSignature("XML document (application/xml)", (0, asciiBytes("<?xml"))),
    FileSignature("UTF-8 text with byte order mark", (0, hexBytes("EFBBBF"))),
    FileSignature("UTF-16 text, little-endian", (0, hexBytes("FFFE"))),
    FileSignature("UTF-16 text, big-endian", (0, hexBytes("FEFF"))),
    FileSignature("Script with a shebang line", (0, asciiBytes("#!"))),
    FileSignature("Windows executable (application/vnd.microsoft.portable-executable)", (0, asciiBytes("MZ"))),
    FileSignature("BMP image (image/bmp)", (0, asciiBytes("BM")))
]

public func detectSignatureType(_ header: [UInt8]) -> String? {
    for sig in fileSignatures {
        var matched = true
        for (offset, magic) in sig.parts {
            guard header.count >= offset + magic.count else { matched = false; break }
            for i in 0..<magic.count where header[offset + i] != magic[i] {
                matched = false
                break
            }
            if !matched { break }
        }
        if matched { return sig.label }
    }
    return nil
}

public func inspectFileHeader(name: String, reportedType: String?, data: Data) -> [(String, String)] {
    let prefix = Array(data.prefix(16))
    let detected: String
    if let d = detectSignatureType(prefix) {
        detected = d
    } else if prefix.isEmpty {
        detected = "Empty file"
    } else {
        detected = "Unknown signature"
    }
    return [
        ("File", name),
        ("Reported type", reportedType ?? "Not reported"),
        ("Detected", detected),
        ("First bytes", prefix.map { hexByte($0) }.joined(separator: " "))
    ]
}

private func hexByte(_ b: UInt8) -> String {
    let s = String(b, radix: 16, uppercase: true)
    return String(repeating: "0", count: max(0, 2 - s.count)) + s
}

public final class MimeTypeTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "mime-types",
        title: "MIME Types",
        description: "Look up MIME types and file extensions",
        sfSymbol: "doc.text.magnifyingglass",
        category: .networkSystem,
        keywords: ["mime", "content type", "media type", "extension", "file type", "magic bytes"]
    )
    public init() {}
}
