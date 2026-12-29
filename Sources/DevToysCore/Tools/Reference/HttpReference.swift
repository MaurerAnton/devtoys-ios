// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

private let rfc9110Codes: [[Int]] = [
    [100, 101],
    [200, 201, 202, 203, 204, 205, 206],
    [300, 301, 302, 303, 304, 305, 306, 307, 308],
    Array(400...417) + [418, 421, 422, 426],
    [500, 501, 502, 503, 504, 505]
]

private let otherSpecs: [Int: String] = [
    102: "RFC 2518 (WebDAV)", 103: "RFC 8297",
    207: "RFC 4918 (WebDAV)", 208: "RFC 5842 (WebDAV)", 226: "RFC 3229",
    423: "RFC 4918 (WebDAV)", 424: "RFC 4918 (WebDAV)", 425: "RFC 8470",
    428: "RFC 6585", 429: "RFC 6585", 431: "RFC 6585", 451: "RFC 7725",
    506: "RFC 2295", 507: "RFC 4918 (WebDAV)", 508: "RFC 5842 (WebDAV)",
    510: "RFC 2774", 511: "RFC 6585"
]

public func httpSpec(_ code: Int) -> String {
    let cls = code / 100
    if cls >= 1 && cls <= rfc9110Codes.count,
       let idx = rfc9110Codes[cls - 1].firstIndex(of: code) {
        return "RFC 9110 \u{00A7}15.\(cls + 1).\(idx + 1)"
    }
    return otherSpecs[code] ?? "Not standardized"
}

public let cacheableByDefaultStatuses: Set<Int> = [200, 203, 204, 206, 300, 301, 308, 404, 405, 410, 414, 501]
public let worthRetryingStatuses: Set<Int> = [408, 425, 429, 502, 503, 504]

public func httpHasBody(_ code: Int) -> Bool {
    code >= 200 && code != 204 && code != 205 && code != 304
}

public let httpStatusHeaders: [Int: String] = [
    101: "Upgrade, Connection",
    103: "Link",
    201: "Location",
    206: "Content-Range",
    300: "Location",
    301: "Location",
    302: "Location",
    303: "Location",
    304: "ETag, Last-Modified, Cache-Control",
    307: "Location",
    308: "Location",
    401: "WWW-Authenticate",
    405: "Allow",
    407: "Proxy-Authenticate",
    408: "Connection: close",
    412: "If-Match, If-Unmodified-Since",
    413: "Retry-After",
    415: "Content-Type, Accept-Encoding",
    416: "Content-Range",
    426: "Upgrade",
    428: "If-Match, If-Unmodified-Since",
    429: "Retry-After",
    503: "Retry-After"
]

public let httpStatusTips: [Int: String] = [
    101: "Seen during a WebSocket handshake. If you get 200 or 400 instead, check the Upgrade and Connection headers and any proxy in between.",
    201: "The URL of the new resource is in the Location header.",
    204: "A common reply to PUT or DELETE. Do not try to parse a body.",
    206: "The reply to a Range request, used for resumable downloads and media seeking.",
    301: "Browsers and search engines cache it for a long time. Use 302 or 307 while you test a redirect.",
    302: "Browsers turn a POST into a GET when they follow it. Use 307 to keep the method.",
    303: "Typical after a form POST, so reloading the page does not submit the form again.",
    304: "The reply to If-None-Match or If-Modified-Since. The client reuses its cached copy.",
    307: "Use it instead of 302 when the method and body must be kept.",
    308: "Use it instead of 301 when the method and body must be kept.",
    400: "Check the JSON or form syntax, the required fields and the Content-Type header.",
    401: "Send credentials in the Authorization header. A missing or expired token is the usual cause.",
    403: "The credentials work but lack permission. Check roles, token scopes, file permissions or a firewall rule.",
    404: "Check the path, a trailing slash, the base path and whether the route exists for this method.",
    405: "The Allow header lists the methods this resource accepts.",
    408: "The client sent the request too slowly. Retry, and check slow networks and keep-alive timeouts.",
    409: "Typical for duplicate keys or edit conflicts. Fetch the current state, then try again.",
    410: "Unlike 404, the server says the resource will not come back. Remove links to it.",
    412: "The resource changed since you fetched it. Get the new ETag, then retry.",
    413: "Send a smaller body or raise the server limit, such as client_max_body_size in nginx.",
    415: "Set Content-Type to a type the server accepts, such as application/json.",
    422: "The body parsed, but a field failed validation. The response body usually names the field.",
    429: "Slow down. Wait for the time in Retry-After, then back off exponentially.",
    500: "A bug or an unhandled exception on the server. Check the server logs.",
    502: "The proxy could not reach the app or got an invalid reply. Check that the app runs and listens on the expected port.",
    503: "The server is overloaded or in maintenance. Retry after the time in Retry-After.",
    504: "The upstream took too long. Look for slow queries, or raise the proxy's read timeout."
]

public struct HttpMethodInfo: Equatable, Sendable {
    public let name: String
    public let description: String
    public let safe: Bool
    public let idempotent: Bool
    public let cacheable: String
    public let requestBody: String

    public init(_ name: String, _ description: String, _ safe: Bool, _ idempotent: Bool, _ cacheable: String, _ requestBody: String) {
        self.name = name
        self.description = description
        self.safe = safe
        self.idempotent = idempotent
        self.cacheable = cacheable
        self.requestBody = requestBody
    }
}

public let httpMethods: [HttpMethodInfo] = [
    HttpMethodInfo("GET", "Fetch a representation of the resource.", true, true, "Yes", "No meaning"),
    HttpMethodInfo("HEAD", "Like GET, but without a response body. Checks headers, size or existence.", true, true, "Yes", "No meaning"),
    HttpMethodInfo("POST", "Send data for the resource to process: create items, submit forms, run actions.", false, false, "Rarely", "Yes"),
    HttpMethodInfo("PUT", "Replace the resource with the request body, or create it at this URL.", false, true, "No", "Yes"),
    HttpMethodInfo("PATCH", "Apply a partial change to the resource (RFC 5789).", false, false, "No", "Yes"),
    HttpMethodInfo("DELETE", "Remove the resource.", false, true, "No", "No meaning"),
    HttpMethodInfo("OPTIONS", "Ask which methods and features the resource supports. Used for CORS preflight.", true, true, "No", "Optional"),
    HttpMethodInfo("TRACE", "Echo the received request back to debug proxies. Usually disabled.", true, true, "No", "No"),
    HttpMethodInfo("CONNECT", "Open a tunnel to the target host, for example HTTPS through a proxy.", false, false, "No", "No meaning")
]

public struct HttpHeaderInfo: Equatable, Sendable {
    public let name: String
    public let kind: String
    public let description: String
    public let example: String

    public init(_ name: String, _ kind: String, _ description: String, _ example: String) {
        self.name = name
        self.kind = kind
        self.description = description
        self.example = example
    }
}

private let reqKind = "Request"
private let resKind = "Response"
private let bothKind = "Request and response"

public let httpHeaderGroups: [(String, [HttpHeaderInfo])] = [
    ("Caching", [
        HttpHeaderInfo("Cache-Control", bothKind, "Caching rules: max-age, no-cache, no-store, private, public, immutable.", "public, max-age=31536000, immutable"),
        HttpHeaderInfo("ETag", resKind, "Version tag of the representation, used by conditional requests.", "\"33a64df5\""),
        HttpHeaderInfo("Last-Modified", resKind, "When the resource last changed.", "Wed, 21 Oct 2015 07:28:00 GMT"),
        HttpHeaderInfo("Expires", resKind, "Date after which the response is stale. Cache-Control max-age wins over it.", "Wed, 21 Oct 2015 07:28:00 GMT"),
        HttpHeaderInfo("Age", resKind, "Seconds the response has been in a shared cache.", "24"),
        HttpHeaderInfo("Vary", resKind, "Request headers that select the representation. Caches store one copy per value.", "Accept-Encoding, Origin")
    ]),
    ("Conditional and range requests", [
        HttpHeaderInfo("If-None-Match", reqKind, "Return 304 if the ETag still matches.", "\"33a64df5\""),
        HttpHeaderInfo("If-Modified-Since", reqKind, "Return 304 if the resource has not changed since this date.", "Wed, 21 Oct 2015 07:28:00 GMT"),
        HttpHeaderInfo("If-Match", reqKind, "Only apply the change if the ETag matches. Prevents lost updates.", "\"33a64df5\""),
        HttpHeaderInfo("If-Unmodified-Since", reqKind, "Only apply the change if the resource has not changed since this date.", "Wed, 21 Oct 2015 07:28:00 GMT"),
        HttpHeaderInfo("Range", reqKind, "Ask for part of the resource.", "bytes=0-1023"),
        HttpHeaderInfo("Accept-Ranges", resKind, "Says the server supports range requests.", "bytes"),
        HttpHeaderInfo("Content-Range", resKind, "Which part of the resource a 206 response holds.", "bytes 0-1023/146515")
    ]),
    ("Content", [
        HttpHeaderInfo("Content-Type", bothKind, "Media type and charset of the body.", "application/json; charset=utf-8"),
        HttpHeaderInfo("Content-Length", bothKind, "Size of the body in bytes.", "348"),
        HttpHeaderInfo("Content-Encoding", bothKind, "Compression applied to the body.", "gzip"),
        HttpHeaderInfo("Content-Disposition", resKind, "Show the body inline or download it as a file.", "attachment; filename=\"report.pdf\""),
        HttpHeaderInfo("Content-Language", resKind, "Language of the content.", "en-US"),
        HttpHeaderInfo("Accept", reqKind, "Media types the client can handle, with optional weights.", "application/json, text/plain;q=0.9"),
        HttpHeaderInfo("Accept-Encoding", reqKind, "Compression formats the client understands.", "gzip, deflate, br, zstd"),
        HttpHeaderInfo("Accept-Language", reqKind, "Preferred languages.", "en-US,en;q=0.9"),
        HttpHeaderInfo("Transfer-Encoding", bothKind, "HTTP/1.1 only: how the body is framed.", "chunked")
    ]),
    ("Authentication and cookies", [
        HttpHeaderInfo("Authorization", reqKind, "Credentials for the server.", "Bearer eyJhbGciOiJIUzI1NiJ9..."),
        HttpHeaderInfo("WWW-Authenticate", resKind, "Sent with 401: how to authenticate.", "Bearer realm=\"api\", error=\"invalid_token\""),
        HttpHeaderInfo("Proxy-Authorization", reqKind, "Credentials for a proxy.", "Basic dXNlcjpwYXNzd29yZA=="),
        HttpHeaderInfo("Proxy-Authenticate", resKind, "Sent with 407: how to authenticate with the proxy.", "Basic realm=\"proxy\""),
        HttpHeaderInfo("Cookie", reqKind, "Cookies the client stored for this site.", "session=abc123; theme=dark"),
        HttpHeaderInfo("Set-Cookie", resKind, "Store a cookie. Add Secure, HttpOnly and SameSite.", "session=abc123; Path=/; Secure; HttpOnly; SameSite=Lax")
    ]),
    ("CORS", [
        HttpHeaderInfo("Origin", reqKind, "Scheme, host and port of the page making the request.", "https://app.example.com"),
        HttpHeaderInfo("Access-Control-Allow-Origin", resKind, "Origin allowed to read the response, or * without credentials.", "https://app.example.com"),
        HttpHeaderInfo("Access-Control-Allow-Methods", resKind, "Preflight reply: methods allowed.", "GET, POST, PUT, DELETE"),
        HttpHeaderInfo("Access-Control-Allow-Headers", resKind, "Preflight reply: request headers allowed.", "Content-Type, Authorization"),
        HttpHeaderInfo("Access-Control-Allow-Credentials", resKind, "Allow cookies and auth headers. Needs an exact origin, not *.", "true"),
        HttpHeaderInfo("Access-Control-Expose-Headers", resKind, "Response headers that scripts may read.", "X-Request-Id"),
        HttpHeaderInfo("Access-Control-Max-Age", resKind, "Seconds the browser may cache the preflight result.", "86400"),
        HttpHeaderInfo("Access-Control-Request-Method", reqKind, "Preflight: the method the real request will use.", "PUT"),
        HttpHeaderInfo("Access-Control-Request-Headers", reqKind, "Preflight: the headers the real request will send.", "Content-Type, Authorization")
    ]),
    ("Security", [
        HttpHeaderInfo("Strict-Transport-Security", resKind, "HSTS: use only HTTPS for this host from now on.", "max-age=63072000; includeSubDomains; preload"),
        HttpHeaderInfo("Content-Security-Policy", resKind, "Where scripts, styles, images and frames may load from.", "default-src 'self'; img-src 'self' data:"),
        HttpHeaderInfo("X-Content-Type-Options", resKind, "Stop browsers from guessing the media type.", "nosniff"),
        HttpHeaderInfo("X-Frame-Options", resKind, "Block framing to prevent clickjacking. CSP frame-ancestors replaces it.", "DENY"),
        HttpHeaderInfo("Referrer-Policy", resKind, "How much of the URL goes into the Referer header.", "strict-origin-when-cross-origin"),
        HttpHeaderInfo("Permissions-Policy", resKind, "Turn browser features such as the camera on or off.", "camera=(), geolocation=(self)"),
        HttpHeaderInfo("Cross-Origin-Opener-Policy", resKind, "Isolate the window from cross-origin popups.", "same-origin"),
        HttpHeaderInfo("Cross-Origin-Embedder-Policy", resKind, "Only load cross-origin resources that opt in.", "require-corp"),
        HttpHeaderInfo("Cross-Origin-Resource-Policy", resKind, "Which origins may embed this resource.", "same-site")
    ]),
    ("Routing and connection", [
        HttpHeaderInfo("Host", reqKind, "Host name and port the request is for. Required in HTTP/1.1.", "api.example.com"),
        HttpHeaderInfo("User-Agent", reqKind, "Identifies the client software.", "curl/8.5.0"),
        HttpHeaderInfo("Referer", reqKind, "URL of the page that linked here. The misspelling is official.", "https://example.com/page"),
        HttpHeaderInfo("Location", resKind, "Target of a redirect, or the URL of a new resource after 201.", "/users/42"),
        HttpHeaderInfo("Retry-After", resKind, "Seconds or a date to wait before retrying, with 429 or 503.", "120"),
        HttpHeaderInfo("Allow", resKind, "Methods the resource supports. Sent with 405.", "GET, HEAD, POST"),
        HttpHeaderInfo("Connection", bothKind, "HTTP/1.1 only: keep the connection open or close it.", "keep-alive"),
        HttpHeaderInfo("Upgrade", bothKind, "Switch protocols, such as to WebSocket.", "websocket"),
        HttpHeaderInfo("Expect", reqKind, "Ask the server to confirm before the body is sent.", "100-continue"),
        HttpHeaderInfo("Forwarded", reqKind, "Standard form of the X-Forwarded-* headers.", "for=192.0.2.60;proto=https;by=203.0.113.43"),
        HttpHeaderInfo("X-Forwarded-For", reqKind, "De facto: client IP and the proxies it passed.", "203.0.113.195, 70.41.3.18"),
        HttpHeaderInfo("X-Forwarded-Proto", reqKind, "De facto: the scheme the client used to reach the proxy.", "https"),
        HttpHeaderInfo("Via", bothKind, "Proxies the message passed through.", "1.1 proxy.example.com"),
        HttpHeaderInfo("Alt-Svc", resKind, "Advertises another endpoint or protocol, such as HTTP/3.", "h3=\":443\"; ma=86400"),
        HttpHeaderInfo("Link", resKind, "Related resources, such as preload hints.", "</style.css>; rel=preload; as=style"),
        HttpHeaderInfo("Server", resKind, "Identifies the server software.", "nginx"),
        HttpHeaderInfo("Date", resKind, "When the message was sent.", "Wed, 21 Oct 2015 07:28:00 GMT"),
        HttpHeaderInfo("X-Request-Id", bothKind, "De facto: traces a request across services and logs.", "f058ebd6-02f7-4d3f-942e-904344e8cde5")
    ])
]

public struct HttpStatusInfo: Equatable, Sendable {
    public let code: Int
    public let name: String
    public let meaning: String

    public init(_ code: Int, _ name: String, _ meaning: String) {
        self.code = code
        self.name = name
        self.meaning = meaning
    }
}

public let httpStatusGroups: [(String, [HttpStatusInfo])] = [
    ("1xx Informational", [
        HttpStatusInfo(100, "Continue", "Headers received; the client should send the request body."),
        HttpStatusInfo(101, "Switching Protocols", "The server is switching to the protocol in the Upgrade header, such as WebSocket."),
        HttpStatusInfo(102, "Processing", "WebDAV: the request was received and is still being processed."),
        HttpStatusInfo(103, "Early Hints", "Preliminary headers, such as Link preloads, sent before the final response.")
    ]),
    ("2xx Success", [
        HttpStatusInfo(200, "OK", "The request succeeded."),
        HttpStatusInfo(201, "Created", "The request succeeded and a new resource was created."),
        HttpStatusInfo(202, "Accepted", "The request was accepted for processing, which has not finished yet."),
        HttpStatusInfo(203, "Non-Authoritative Information", "Success, but the payload was modified by a proxy."),
        HttpStatusInfo(204, "No Content", "Success with no response body."),
        HttpStatusInfo(205, "Reset Content", "Success; the client should reset the document view, such as a form."),
        HttpStatusInfo(206, "Partial Content", "Only the byte range asked for in the Range header is returned."),
        HttpStatusInfo(207, "Multi-Status", "WebDAV: the body holds separate status codes for several resources."),
        HttpStatusInfo(208, "Already Reported", "WebDAV: members of this binding were already listed earlier."),
        HttpStatusInfo(226, "IM Used", "The response is the result of instance manipulations, such as a delta.")
    ]),
    ("3xx Redirection", [
        HttpStatusInfo(300, "Multiple Choices", "The resource has several representations to choose from."),
        HttpStatusInfo(301, "Moved Permanently", "The resource has a new permanent URL, given in Location."),
        HttpStatusInfo(302, "Found", "The resource is temporarily at another URL, given in Location."),
        HttpStatusInfo(303, "See Other", "Fetch the result from another URL with GET."),
        HttpStatusInfo(304, "Not Modified", "The cached copy is still valid; no body is sent."),
        HttpStatusInfo(305, "Use Proxy", "Deprecated: the resource must be accessed through a proxy."),
        HttpStatusInfo(307, "Temporary Redirect", "Like 302, but the method and body must not change."),
        HttpStatusInfo(308, "Permanent Redirect", "Like 301, but the method and body must not change.")
    ]),
    ("4xx Client error", [
        HttpStatusInfo(400, "Bad Request", "The request is malformed or invalid."),
        HttpStatusInfo(401, "Unauthorized", "Authentication is missing or invalid."),
        HttpStatusInfo(402, "Payment Required", "Reserved; some APIs use it when payment is needed."),
        HttpStatusInfo(403, "Forbidden", "Authenticated, but not allowed to access this resource."),
        HttpStatusInfo(404, "Not Found", "No resource exists at this URL."),
        HttpStatusInfo(405, "Method Not Allowed", "The resource does not support this HTTP method."),
        HttpStatusInfo(406, "Not Acceptable", "No representation matches the Accept headers."),
        HttpStatusInfo(407, "Proxy Authentication Required", "The client must authenticate with the proxy first."),
        HttpStatusInfo(408, "Request Timeout", "The server gave up waiting for the request."),
        HttpStatusInfo(409, "Conflict", "The request conflicts with the current state of the resource."),
        HttpStatusInfo(410, "Gone", "The resource was removed permanently."),
        HttpStatusInfo(411, "Length Required", "The request needs a Content-Length header."),
        HttpStatusInfo(412, "Precondition Failed", "A conditional header, such as If-Match, did not hold."),
        HttpStatusInfo(413, "Content Too Large", "The request body is larger than the server allows. Formerly Payload Too Large."),
        HttpStatusInfo(414, "URI Too Long", "The URL is longer than the server will process."),
        HttpStatusInfo(415, "Unsupported Media Type", "The server does not accept this Content-Type."),
        HttpStatusInfo(416, "Range Not Satisfiable", "The requested byte range is outside the resource."),
        HttpStatusInfo(417, "Expectation Failed", "The Expect header cannot be met."),
        HttpStatusInfo(418, "I'm a teapot", "April Fools' joke from RFC 2324; the server refuses to brew coffee."),
        HttpStatusInfo(421, "Misdirected Request", "The request reached a server that cannot answer for this host."),
        HttpStatusInfo(422, "Unprocessable Content", "The syntax is valid, but the content fails validation. Formerly Unprocessable Entity."),
        HttpStatusInfo(423, "Locked", "WebDAV: the resource is locked."),
        HttpStatusInfo(424, "Failed Dependency", "WebDAV: an action this request depends on failed."),
        HttpStatusInfo(425, "Too Early", "The server will not process a request that might be replayed."),
        HttpStatusInfo(426, "Upgrade Required", "The client must switch to the protocol in the Upgrade header."),
        HttpStatusInfo(428, "Precondition Required", "The request must be conditional, such as with If-Match."),
        HttpStatusInfo(429, "Too Many Requests", "Rate limit hit; see Retry-After for when to try again."),
        HttpStatusInfo(431, "Request Header Fields Too Large", "One header, or all headers together, are too large."),
        HttpStatusInfo(451, "Unavailable For Legal Reasons", "Access is blocked for legal reasons, such as censorship.")
    ]),
    ("5xx Server error", [
        HttpStatusInfo(500, "Internal Server Error", "An unexpected error occurred on the server."),
        HttpStatusInfo(501, "Not Implemented", "The server does not support this functionality."),
        HttpStatusInfo(502, "Bad Gateway", "A gateway or proxy got an invalid response from upstream."),
        HttpStatusInfo(503, "Service Unavailable", "The server is overloaded or down for maintenance."),
        HttpStatusInfo(504, "Gateway Timeout", "A gateway or proxy got no timely response from upstream."),
        HttpStatusInfo(505, "HTTP Version Not Supported", "The server does not support this HTTP version."),
        HttpStatusInfo(506, "Variant Also Negotiates", "Content negotiation is misconfigured into a loop."),
        HttpStatusInfo(507, "Insufficient Storage", "WebDAV: the server cannot store what is needed to finish."),
        HttpStatusInfo(508, "Loop Detected", "WebDAV: an infinite loop was found while processing."),
        HttpStatusInfo(510, "Not Extended", "The request needs further extensions to be fulfilled."),
        HttpStatusInfo(511, "Network Authentication Required", "Sign in to the network first, such as a captive portal.")
    ])
]

public func filterStatuses(_ query: String) -> [(String, [HttpStatusInfo])] {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if q.isEmpty { return httpStatusGroups }
    let lower = q.lowercased()
    return httpStatusGroups.compactMap { group, statuses in
        let filtered = statuses.filter {
            String($0.code).hasPrefix(q) ||
                $0.name.lowercased().contains(lower) ||
                $0.meaning.lowercased().contains(lower)
        }
        return filtered.isEmpty ? nil : (group, filtered)
    }
}

public func filterHeaders(_ query: String) -> [(String, [HttpHeaderInfo])] {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if q.isEmpty { return httpHeaderGroups }
    let lower = q.lowercased()
    return httpHeaderGroups.compactMap { group, headers in
        let filtered = headers.filter {
            $0.name.lowercased().contains(lower) || $0.description.lowercased().contains(lower)
        }
        return filtered.isEmpty ? nil : (group, filtered)
    }
}

public final class HttpStatusTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "http-status",
        title: "HTTP Reference",
        description: "HTTP status codes, methods and headers",
        sfSymbol: "globe",
        category: .networkSystem,
        keywords: ["http", "status", "codes", "methods", "headers", "cors", "rfc"]
    )
    public init() {}
}
