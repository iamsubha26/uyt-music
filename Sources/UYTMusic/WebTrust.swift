import Foundation

enum WebTrust {
    static let musicHost = "music.youtube.com"

    static func secureHost(_ url: URL) -> String? {
        guard url.scheme == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443 else { return nil }
        return url.host?.lowercased()
    }

    static func isMusic(_ url: URL?) -> Bool {
        url.flatMap(secureHost) == musicHost
    }

    static func isSignInRedirect(_ url: URL) -> Bool {
        switch secureHost(url) {
        case "accounts.google.com": url.path == "/ServiceLogin"
        case "accounts.youtube.com": ["/SetSID", "/accounts/SetSID"].contains(url.path)
        case "www.youtube.com": url.path == "/signin"
        default: false
        }
    }

    static func allowsPage(_ url: URL) -> Bool {
        switch secureHost(url) {
        case musicHost, "accounts.google.com", "consent.google.com", "consent.youtube.com":
            return true
        case "accounts.youtube.com":
            return isSignInRedirect(url)
        case "www.youtube.com":
            return url.path == "/signin" && URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.contains(URLQueryItem(name: "action_handle_signin", value: "true")) == true
        default:
            return false
        }
    }

    static func allowsFrame(_ url: URL) -> Bool {
        secureHost(url) != nil || ["about:blank", "about:srcdoc"].contains(url.absoluteString)
    }

    static func allowsArtwork(_ url: URL) -> Bool {
        guard let host = secureHost(url) else { return false }
        return host == "i.ytimg.com" || host == "i9.ytimg.com" ||
            host.hasSuffix(".googleusercontent.com") || host.hasSuffix(".ggpht.com")
    }
}
