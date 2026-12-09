import Foundation

@main
struct WebTrustChecks {
    static func main() {
        func url(_ value: String) -> URL { URL(string: value)! }
        precondition(WebTrust.allowsPage(url("https://music.youtube.com/")))
        precondition(WebTrust.allowsPage(url("https://accounts.google.com/ServiceLogin")))
        precondition(WebTrust.allowsPage(url("https://accounts.youtube.com/accounts/SetSID")))
        precondition(WebTrust.allowsPage(url("https://www.youtube.com/signin?action_handle_signin=true")))
        precondition(!WebTrust.allowsPage(url("https://www.youtube.com/signin")))
        precondition(!WebTrust.allowsPage(url("https://music.youtube.com.example.org/")))
        precondition(!WebTrust.allowsPage(url("https://music.youtube.com:444/")))
        precondition(!WebTrust.allowsPage(url("https://alice:secret@music.youtube.com/")))
        precondition(!WebTrust.allowsFrame(url("file:///etc/hosts")))
        precondition(!WebTrust.allowsFrame(url("http://music.youtube.com/")))
        precondition(WebTrust.allowsFrame(url("about:blank")))
        precondition(WebTrust.allowsArtwork(url("https://lh3.googleusercontent.com/example")))
        precondition(!WebTrust.allowsArtwork(url("https://googleusercontent.com.example.org/image")))
        precondition(!WebTrust.allowsArtwork(url("https://example.org/image")))
        print("Web navigation, frame, and artwork trust checks passed.")
    }
}
