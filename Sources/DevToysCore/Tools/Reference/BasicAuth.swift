// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum BasicAuthError: Error, LocalizedError, Equatable {
    case usernameColon
    case invalidBase64
    case noColon

    public var errorDescription: String? {
        switch self {
        case .usernameColon: return "The username cannot contain a colon (:). Remove it; only the password may contain one."
        case .invalidBase64: return "This is not valid Base64. Paste the header or the value after \"Basic\"."
        case .noColon: return "The decoded text has no colon, so it is not user:password. Check that you pasted a Basic auth value."
        }
    }
}

public func basicAuthToken(user: String, password: String) throws -> String {
    guard !user.contains(":") else {
        throw BasicAuthError.usernameColon
    }
    let raw = "\(user):\(password)"
    return Data(raw.utf8).base64EncodedString()
}

public func parseBasicAuth(_ input: String) throws -> (String, String) {
    var token = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if let rx = try? NSRegularExpression(pattern: "^authorization\\s*:\\s*", options: .caseInsensitive) {
        token = rx.stringByReplacingMatches(in: token, range: NSRange(location: 0, length: (token as NSString).length), withTemplate: "")
    }
    if let rx = try? NSRegularExpression(pattern: "^basic\\s+", options: .caseInsensitive) {
        token = rx.stringByReplacingMatches(in: token, range: NSRange(location: 0, length: (token as NSString).length), withTemplate: "")
    }
    token = token.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let data = Data(base64Encoded: token, options: []) else {
        throw BasicAuthError.invalidBase64
    }
    let text = String(decoding: data, as: UTF8.self)
    guard let colon = text.firstIndex(of: ":") else {
        throw BasicAuthError.noColon
    }
    let user = String(text[..<colon])
    let password = String(text[text.index(after: colon)...])
    return (user, password)
}

public final class BasicAuthTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "basic-auth",
        title: "Basic Auth Header",
        description: "Build and decode HTTP Basic auth headers",
        sfSymbol: "person.badge.key",
        category: .encodersDecoders,
        keywords: ["basic", "auth", "authorization", "header", "http", "base64", "credentials", "curl"]
    )
    public init() {}
}
