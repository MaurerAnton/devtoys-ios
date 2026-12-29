// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import UIKit

public func exifTransform(_ orientation: Int) -> (degrees: Int, mirror: Bool) {
    switch orientation {
    case 2: return (0, true)
    case 3: return (180, false)
    case 4: return (180, true)
    case 5: return (90, true)
    case 6: return (90, false)
    case 7: return (270, true)
    case 8: return (270, false)
    default: return (0, false)
    }
}

public func imageBase64Body(_ text: String) -> String {
    let afterComma: String
    if let comma = text.firstIndex(of: ",") {
        afterComma = String(text[text.index(after: comma)...])
    } else {
        afterComma = text
    }
    return afterComma.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
}

public func encodeImageBase64(_ bytes: [UInt8], mime: String, addPrefix: Bool) -> String {
    let b64 = base64EncodeBytes(bytes, urlSafe: false, padding: true)
    return (addPrefix ? "data:\(mime);base64," : "") + b64
}

public func detectImageMimeType(_ bytes: [UInt8]) -> String {
    if let ft = detectFileType(bytes) {
        switch ft.ext {
        case "png": return "image/png"
        case "jpg": return "image/jpeg"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        default: break
        }
    }
    if bytes.count >= 12 {
        let tag = String(bytes: bytes[8..<12], encoding: .ascii)
        if tag == "AVIF" || tag == "avis" { return "image/avif" }
        if tag == "heic" || tag == "heix" { return "image/heic" }
    }
    return "image/png"
}

public func uprightImage(_ image: UIImage, orientation: Int) -> UIImage {
    let (deg, mirror) = exifTransform(orientation)
    if deg == 0 && !mirror {
        return image.fixOrientationIfNeeded()
    }
    let radians = CGFloat(deg) * .pi / 180.0
    let size = image.size
    let rotatedSize = (deg == 90 || deg == 270) ? CGSize(width: size.height, height: size.width) : size
    let renderer = UIGraphicsImageRenderer(size: rotatedSize)
    return renderer.image { ctx in
        let cg = ctx.cgContext
        cg.translateBy(x: rotatedSize.width / 2, y: rotatedSize.height / 2)
        cg.rotate(by: radians)
        if mirror {
            cg.scaleBy(x: -1, y: 1)
        }
        image.draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
    }
}

extension UIImage {
    public func fixOrientationIfNeeded() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

public func scaledPreviewImage(_ image: UIImage, maxSide: CGFloat = 2048) -> UIImage {
    let longest = max(image.size.width, image.size.height)
    if longest <= maxSide { return image }
    let ratio = maxSide / longest
    let newSize = CGSize(width: max(1, floor(image.size.width * ratio)), height: max(1, floor(image.size.height * ratio)))
    let renderer = UIGraphicsImageRenderer(size: newSize)
    return renderer.image { _ in
        image.draw(in: CGRect(origin: .zero, size: newSize))
    }
}

public struct ImageBase64Tool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "image-base64",
        title: "Image ↔ Base64",
        description: "Turn images into Base64 and back",
        sfSymbol: "photo",
        category: .graphics,
        keywords: ["image", "base64", "encode", "decode", "picture"],
        accepts: [.image]
    )
    public init() {}
}
