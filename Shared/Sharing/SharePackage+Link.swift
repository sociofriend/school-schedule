import Foundation

/// Tappable link for a SharePackage, so text-only messengers still carry it: `https://<host>/s/#<payload>`
/// (universal link with a web fallback) or `dasacucak://s#<payload>`. Payload = base64url(raw deflate(JSON)).
/// The payload sits in the fragment, so the server never sees it. Attachments travel only in the file.
extension SharePackage {
    static let urlScheme = "dasacucak"
    static let linkPath = "/s/"
    /// Messengers cut very long links; bigger shares go as a file only.
    static let maxLinkLength = 8_000
    static let defaultLinkHost = "dasacucak-class-server.onrender.com"

    /// `ShareLinkHost` in Info.plist (build setting `SHARE_LINK_HOST`).
    static var linkHost: String {
        let host = (Bundle.main.object(forInfoDictionaryKey: "ShareLinkHost") as? String) ?? ""
        return host.isEmpty || host.hasPrefix("$(") ? defaultLinkHost : host
    }

    var link: URL? { link(host: Self.linkHost) }

    func link(host: String) -> URL? {
        guard let payload = linkPayload, let url = URL(string: "https://\(host)\(Self.linkPath)#\(payload)"),
              url.absoluteString.count <= Self.maxLinkLength else { return nil }
        return url
    }

    /// Custom-scheme twin of `link`, used by the web fallback page.
    var appLink: URL? { linkPayload.flatMap { URL(string: "\(Self.urlScheme)://s#\($0)") } }

    /// Decodes a link made by `link` or `appLink`; nil for any other URL.
    init?(link url: URL) {
        let isWeb = url.scheme == "https" && url.path.hasPrefix("/s")
        guard isWeb || url.scheme == Self.urlScheme, let fragment = url.fragment,
              let packed = Data(base64URLEncoded: fragment),
              let json = try? (packed as NSData).decompressed(using: .zlib) as Data,
              let package = try? SharePackage.decode(json) else { return nil }
        self = package
    }

    /// True for URLs shaped like share links, even when the payload is broken.
    static func isLink(_ url: URL) -> Bool {
        url.scheme == urlScheme || (url.scheme == "https" && url.path.hasPrefix("/s"))
    }

    private var linkPayload: String? {
        var light = self
        if case .note(var note) = content {
            note.attachments = []
            light.content = .note(note)
        }
        guard let json = try? light.encoded(),
              let packed = try? (json as NSData).compressed(using: .zlib) as Data else { return nil }
        return packed.base64URLEncoded
    }
}

extension Data {
    /// RFC 4648 §5, no padding.
    var base64URLEncoded: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URLEncoded string: String) {
        var base64 = string.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        self.init(base64Encoded: base64)
    }
}
