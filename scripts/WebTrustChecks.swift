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
        checkPlaybackClock()
        checkCatalogRefresh()
    }

    static func checkPlaybackClock() {
        var clock = PlaybackClock(position: 12, duration: 40, rate: 1.5, sampledAt: 100)
        precondition(clock.isAdvancing)
        precondition(clock.position(at: 100.5) == 12.75)
        precondition(clock.position(at: 90) == 12)
        precondition(clock.position(at: 104) == 13.875)
        clock = PlaybackClock(position: 30, duration: 40, rate: 0, sampledAt: 105)
        precondition(!clock.isAdvancing && clock.position(at: 110) == 30)
        clock = PlaybackClock(position: 39.5, duration: 40, rate: 1, sampledAt: 111)
        precondition(clock.position(at: 112) == 40)
        print("Playback clock checks passed.")
    }
    static func checkCatalogRefresh() {
        var refresh = CatalogRefresh()
        precondition(refresh.shouldScan(revision: 0, now: 10))
        precondition(refresh.shouldPublish(isEmpty: false, now: 10))
        precondition(!refresh.shouldScan(revision: 1, now: 10.1))
        precondition(refresh.shouldScan(revision: 1, now: 10.85))
        precondition(!refresh.shouldPublish(isEmpty: true, now: 10.85))
        precondition(refresh.shouldScan(revision: 1, now: 12))
        precondition(!refresh.shouldPublish(isEmpty: true, now: 12))
        precondition(refresh.shouldScan(revision: 1, now: 13))
        precondition(refresh.shouldPublish(isEmpty: true, now: 13))
        precondition(!refresh.shouldScan(revision: 1, now: 15))
        precondition(refresh.shouldScan(revision: 1, now: 28))
        refresh.invalidate()
        precondition(refresh.shouldScan(revision: 1, now: 28.1))
        refresh.retrySoon()
        precondition(refresh.shouldScan(revision: 1, now: 29))
        print("Live catalog refresh checks passed.")
    }

}
