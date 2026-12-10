import AppKit
import Observation
import WebKit

enum LibraryPage: String, CaseIterable {
    case home = "Home"
    case explore = "Explore"
    case library = "Library"
    case likes = "Liked music"

    var icon: String {
        switch self {
        case .home: "house"
        case .explore: "safari"
        case .library: "square.stack"
        case .likes: "heart"
        }
    }

    var path: String {
        switch self {
        case .home: "/"
        case .explore: "/explore"
        case .library: "/library"
        case .likes: "/playlist"
        }
    }
}

struct Playback: Equatable {
    var title = ""
    var artist = ""
    var playing = false
    var position = 0.0
    var duration = 0.0
    var volume = 1.0
    var muted = false
    var clock = PlaybackClock()
    var animatesVisualizer: Bool { playing && clock.isAdvancing && !muted && volume > 0 }
    var canGoBack = false
    var canGoForward = false
}

@MainActor
@Observable
final class MusicSession: NSObject, WKNavigationDelegate, WKUIDelegate {
    private static let home = URL(string: "https://music.youtube.com/")!
    private static let world = WKContentWorld.world(name: "CurrentPlayback")
    let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    private var ruleList: WKContentRuleList?
    private var started = false
    @ObservationIgnored private var monitorTask: Task<Void, Never>?
    private var initialNavigationPending = false
    private var lastRequestedURL = home
    private var signInRecovery: Task<Void, Never>?
    var loading = true
    var pageError: String?
    var filterError: String?
    var blockedAds = UserDefaults.standard.object(forKey: "blockAds") as? Bool ?? true
    var playback = Playback()
    var catalog: CatalogSnapshot?
    var showService = false
    private var catalogURL: URL?
    private var openedCatalogItem: CatalogItem?
    @ObservationIgnored private var catalogRefresh = CatalogRefresh()
    @ObservationIgnored private var documentGeneration: UInt64 = 0
    @ObservationIgnored private var synchronizing = false

    var catalogTitle: String {
        let url = currentURL?.path == "/watch" ? catalogURL : currentURL
        if let page = libraryPage(at: url) { return page.rawValue }
        if url?.path == "/search" { return "Search Results" }
        if url?.path == "/new_releases" { return "New Releases" }
        if let title = catalog?.title, !title.isEmpty { return title }
        if let item = openedCatalogItem, item.url == url { return item.title }
        return "Music"
    }

    var serviceVisible: Bool {
        showService || (currentURL?.host != nil && currentURL?.host != Self.home.host)
    }

    var catalogLoading: Bool {
        loading || catalog == nil
    }
    var currentURL: URL?
    var canGoBack = false
    var canGoForward = false

    override init() {
        super.init()
        // A default WKWebView user agent lacks the Safari version token YouTube Music expects.
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
            + "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Safari/605.1.15"
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    func startMonitoring() {
        guard monitorTask == nil else { return }
        monitorTask = Task { [weak self] in
            await self?.start()
            while !Task.isCancelled {
                guard self != nil else { return }
                await self?.synchronize()
                do { try await Task.sleep(for: .milliseconds(850)) }
                catch { return }
            }
        }
    }

    private func start() async {
        guard !started else { return }
        started = true
        initialNavigationPending = true
        do {
            ruleList = try await WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "CurrentAds1", encodedContentRuleList: Self.adRules
            )
            if ruleList == nil { filterError = "Network filtering is unavailable. Playback filtering is still active." }
        } catch {
            filterError = "Network filtering is unavailable. Playback filtering is still active."
        }
        applyFilter()
        initialNavigationPending = false
        load(lastRequestedURL)
    }

    func setBlocking(_ enabled: Bool) {
        guard enabled != blockedAds else { return }
        blockedAds = enabled
        UserDefaults.standard.set(enabled, forKey: "blockAds")
        applyFilter()
        guard !initialNavigationPending else { return }
        Task {
            if !enabled, WebTrust.isMusic(webView.url) {
                _ = try? await script("globalThis.stopUYTAdFilter?.();")
            }
            reload()
        }
    }

    private func applyFilter() {
        let controller = webView.configuration.userContentController
        controller.removeAllContentRuleLists()
        controller.removeAllUserScripts()
        guard blockedAds else { return }
        if let ruleList { controller.add(ruleList) }
        controller.addUserScript(WKUserScript(
            source: InStreamAdFilter.script,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: Self.world
        ))
    }

    func open(_ page: LibraryPage) {
        showService = false
        var url = URLComponents(url: Self.home, resolvingAgainstBaseURL: false)!
        url.path = page.path
        if page == .likes { url.queryItems = [URLQueryItem(name: "list", value: "LM")] }
        guard let target = url.url else { return }
        if webView.url == target {
            requestCatalogSync()
            return
        }
        Task {
            if WebTrust.isMusic(webView.url), !loading,
               let clicked = try? await script(Self.followLink, arguments: ["target": target.absoluteString]) as? Bool,
               clicked { return }
            load(target)
        }
    }

    func openNewReleases() {
        showService = false
        guard let url = URL(string: "/new_releases", relativeTo: Self.home)?.absoluteURL else { return }
        Task {
            if WebTrust.isMusic(webView.url),
               let clicked = try? await script(Self.followLink, arguments: ["target": url.absoluteString]) as? Bool,
               clicked { return }
            load(url)
        }
    }

    func search(_ text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        showService = false
        var url = URLComponents(url: Self.home, resolvingAgainstBaseURL: false)!
        url.path = "/search"
        url.queryItems = [URLQueryItem(name: "q", value: query)]
        if let target = url.url { load(target) }
    }

    var selectedPage: LibraryPage? {
        libraryPage(at: currentURL?.path == "/watch" ? catalogURL : currentURL)
    }

    private func libraryPage(at url: URL?) -> LibraryPage? {
        guard let currentURL = url, currentURL.host == Self.home.host else { return nil }
        if currentURL.path == "/playlist",
           URLComponents(url: currentURL, resolvingAgainstBaseURL: false)?
            .queryItems?.contains(URLQueryItem(name: "list", value: "LM")) == true { return .likes }
        if currentURL.path.isEmpty { return .home }
        return LibraryPage.allCases.first { $0 != .likes && $0.path == currentURL.path }
    }

    func openCatalogItem(_ item: CatalogItem) {
        guard WebTrust.isMusic(item.url) else { return }
        if item.kind != .song { openedCatalogItem = item }
        Task {
            if let clicked = try? await script(Self.followLink, arguments: ["target": item.url.absoluteString]) as? Bool,
               clicked { return }
            load(item.url)
        }
    }

    func requestCatalogSync() {
        catalogRefresh.invalidate()
        Task { await synchronize() }
    }

    private func refreshCatalog(_ url: URL, generation: UInt64) async {
        guard url.path != "/watch", !showService else { return }
        let revision = (try? await script(MusicCatalog.revision)) as? Int
        guard documentGeneration == generation, webView.url == url, !loading, !showService,
              catalogRefresh.shouldScan(revision: revision, now: ProcessInfo.processInfo.systemUptime) else { return }
        let payload = (try? await script(MusicCatalog.read)) as? String
        guard documentGeneration == generation, webView.url == url, !loading, !showService else { return }
        guard let payload, let result = try? JSONDecoder().decode(CatalogSnapshot.self, from: Data(payload.utf8)) else {
            catalogRefresh.retrySoon()
            return
        }
        if catalogRefresh.shouldPublish(isEmpty: result.isEmpty, now: ProcessInfo.processInfo.systemUptime),
           catalog != result {
            catalog = result
        }
    }

    private func load(_ target: URL) {
        let policy: URLRequest.CachePolicy = WebTrust.isMusic(target) && target.path != "/watch"
            ? .reloadIgnoringLocalCacheData : .useProtocolCachePolicy
        load(URLRequest(url: target, cachePolicy: policy))
    }

    private func load(_ request: URLRequest) {
        guard let target = request.url else { return }
        lastRequestedURL = target
        guard !initialNavigationPending else { return }
        pageError = nil
        loading = true
        webView.load(request)
    }

    func reload() { load(pageError == nil ? webView.url ?? lastRequestedURL : lastRequestedURL) }

    func returnToMusic() {
        showService = false
        load(Self.home)
    }

    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }

    func synchronize() async {
        guard !synchronizing else { return }
        synchronizing = true
        defer { synchronizing = false }
        let navigatedURL = webView.url
        let generation = documentGeneration
        currentURL = navigatedURL
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        guard !loading else { return }
        guard let navigatedURL, WebTrust.isMusic(navigatedURL) else {
            if playback != Playback() { playback = Playback() }
            return
        }
        if navigatedURL.path != "/watch", !showService, navigatedURL != catalogURL {
            catalogURL = navigatedURL
            catalog = nil
            catalogRefresh.invalidate()
        }
        let result = (try? await script(Self.readPlayback)) as? [String: Any]
        guard documentGeneration == generation, webView.url == navigatedURL, !loading else { return }
        if let result { updatePlayback(result) }
        await refreshCatalog(navigatedURL, generation: generation)
    }

    private func updatePlayback(_ result: [String: Any]) {
        var snapshot = Playback()
        snapshot.title = result["title"] as? String ?? ""
        snapshot.artist = result["artist"] as? String ?? ""
        snapshot.playing = result["playing"] as? Bool ?? false
        snapshot.position = result["position"] as? Double ?? 0
        snapshot.duration = result["duration"] as? Double ?? 0
        snapshot.volume = result["volume"] as? Double ?? 1
        snapshot.muted = result["muted"] as? Bool ?? false
        if snapshot.playing {
            let rate = result["clockRate"] as? Double ?? 0
            snapshot.clock = PlaybackClock(
                position: snapshot.position, duration: snapshot.duration,
                rate: rate.isFinite && rate > 0 ? rate : 0,
                sampledAt: rate.isFinite && rate > 0 ? ProcessInfo.processInfo.systemUptime : 0
            )
        } else {
            snapshot.clock = PlaybackClock(position: snapshot.position, duration: snapshot.duration)
        }
        snapshot.canGoBack = result["previous"] as? Bool ?? false
        snapshot.canGoForward = result["next"] as? Bool ?? false
        if playback != snapshot { playback = snapshot }
    }

    enum AudioQualitySettingsResult: String {
        case opened, signInRequired, unavailable
    }

    func openAudioQualitySettings() async -> AudioQualitySettingsResult {
        guard !loading, WebTrust.isMusic(webView.url),
              let status = (try? await script(Self.openQualitySettings)) as? String,
              let result = AudioQualitySettingsResult(rawValue: status) else { return .unavailable }
        if result == .opened { showService = true }
        return result
    }

    private static let openQualitySettings = #"""
        const visible = element => element?.getClientRects().length > 0;
        const label = element => (element?.getAttribute("aria-label") || element?.textContent || "").trim();
        const find = (selector, pattern) => [...document.querySelectorAll(selector)]
            .find(element => visible(element) && pattern.test(label(element)));
        const waitFor = async (selector, pattern) => {
            for (let attempt = 0; attempt < 16; attempt++) {
                const element = find(selector, pattern);
                if (element) return element;
                await new Promise(resolve => setTimeout(resolve, 75));
            }
            return null;
        };

        const signInLinks = [...document.querySelectorAll("ytmusic-nav-bar a[href]")];
        if (signInLinks.some(link => visible(link) && new URL(link.href).hostname === "accounts.google.com")) {
            return "signInRequired";
        }

        const playbackTabs = "ytmusic-settings-dialog tp-yt-paper-tab, ytmusic-settings-dialog [role=tab], ytmusic-settings-dialog button, ytmusic-settings-dialog tp-yt-paper-item, ytmusic-settings-page [role=tab]";

        let playback = find(playbackTabs, /^playback(?: & restrictions)?$/i);
        if (!playback) {
            const menuItems = "ytmusic-popup-container tp-yt-paper-item, ytmusic-popup-container [role=menuitem], ytmusic-multi-page-menu-renderer ytmusic-icon-label-renderer, ytmusic-multi-page-menu-renderer ytd-compact-link-renderer, ytmusic-popup-container ytmusic-menu-navigation-item-renderer";
            let settings = find(menuItems, /^settings$/i);
            if (!settings) {
                const account = document.querySelector(
                    "ytmusic-nav-bar ytmusic-settings-button button, ytmusic-nav-bar ytmusic-settings-button tp-yt-paper-icon-button, ytmusic-nav-bar #avatar-btn, ytmusic-nav-bar [aria-label=Settings]"
                );
                if (!visible(account)) return "unavailable";
                account.click();
                settings = await waitFor(menuItems, /^settings$/i);
            }
            if (!settings) return "unavailable";
            (settings.querySelector("a, button") || settings).click();
            playback = await waitFor(playbackTabs, /^playback(?: & restrictions)?$/i);
        }
        playback?.click();
        return playback || [...document.querySelectorAll("ytmusic-settings-dialog, ytmusic-settings-page")].some(visible)
            ? "opened" : "unavailable";
        """#

    func togglePlay() {
        control("if (media.paused) await media.play(); else media.pause();")
    }

    func skip(forward: Bool) {
        control("queueButton(forward)?.click();", arguments: ["forward": forward])
    }

    func seek(_ seconds: Double) {
        control("if (Number.isFinite(media.duration)) media.currentTime = Math.min(value, media.duration);",
                arguments: ["value": max(0, seconds)])
    }

    func setVolume(_ value: Double) {
        control("media.volume = value; media.muted = false;",
                arguments: ["value": min(max(0, value), 1)])
    }

    func toggleMute() { control("media.muted = !media.muted;") }

    private func control(_ code: String, arguments: [String: Any] = [:]) {
        guard pageError == nil, !loading, WebTrust.isMusic(webView.url) else { return }
        Task {
            _ = try? await script(Self.mediaSelectors + "if (!media) return;\n" + code,
                                  arguments: arguments)
            await synchronize()
        }
    }

    private func script(_ code: String, arguments: [String: Any] = [:]) async throws -> Any? {
        try await webView.callAsyncJavaScript(
            "if (location.origin !== 'https://music.youtube.com') return null;\n" + code,
            arguments: arguments, in: nil, contentWorld: Self.world
        )
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        signInRecovery?.cancel()
        documentGeneration &+= 1
        catalogRefresh.invalidate()
        playback = Playback()
        loading = true
        pageError = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if let url = webView.url, url.path != "/watch" {
            catalogURL = nil
            catalog = nil
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        currentURL = webView.url
        guard let currentURL else { return }
        lastRequestedURL = currentURL
        guard WebTrust.isSignInRedirect(currentURL) else {
            Task { await synchronize() }
            return
        }
        signInRecovery = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) }
            catch { return }
            guard let self, webView.url == currentURL, !webView.isLoading else { return }
            let blank = (try? await webView.callAsyncJavaScript(
                "return !document.body?.innerText.trim();",
                arguments: [:], in: nil, contentWorld: Self.world
            )) as? Bool
            guard blank == true, !Task.isCancelled, webView.url == currentURL, !webView.isLoading else { return }
            self.pageError = "Google sign-in didn’t return to YouTube Music. Go back to Music and try signing in again if needed."
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        report(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        report(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loading = false
        playback = Playback()
        pageError = "The music player closed unexpectedly."
    }

    private func report(_ error: Error) {
        let failure = error as NSError
        if failure.domain == NSURLErrorDomain, failure.code == NSURLErrorCancelled { return }
        loading = false
        playback = Playback()
        pageError = error.localizedDescription
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url, !action.shouldPerformDownload else {
            decisionHandler(.cancel)
            return
        }
        if action.targetFrame?.isMainFrame == false {
            decisionHandler(WebTrust.allowsFrame(url) ? .allow : .cancel)
            return
        }
        if WebTrust.allowsPage(url),
           action.targetFrame != nil || action.sourceFrame.isMainFrame {
            decisionHandler(.allow)
            return
        }
        if action.navigationType == .linkActivated, action.sourceFrame.isMainFrame,
           WebTrust.isMusic(action.sourceFrame.request.url), WebTrust.secureHost(url) != nil {
            NSWorkspace.shared.open(url)
        }
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard let url = response.response.url, response.canShowMIMEType,
              response.isForMainFrame ? WebTrust.allowsPage(url) : WebTrust.allowsFrame(url) else {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.deny)
    }

    @available(macOS 27.0, *)
    func webView(_ webView: WKWebView, requestGeolocationPermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.deny)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.sourceFrame.isMainFrame, !action.shouldPerformDownload,
           let url = action.request.url, WebTrust.allowsPage(url) { load(action.request) }
        return nil
    }

    private static let followLink = """
        const link = [...document.querySelectorAll("a[href]")].find(anchor => anchor.href === target);
        if (!link) return false;
        link.click();
        return true;
        """

    private static let mediaSelectors = """
        const bar = document.querySelector("ytmusic-player-bar");
        const queueButton = forward => {
            const direction = forward ? "next" : "previous";
            const control = "button, tp-yt-paper-icon-button, [role=button]";
            const legacy = bar?.querySelector("." + direction + "-button, #" + direction + "-button");
            const labeled = [...document.querySelectorAll(control)].filter(element => {
                const name = (element.getAttribute("aria-label") || element.getAttribute("title") || "")
                    .trim().toLowerCase();
                return name === direction || name === direction + " track" || name === direction + " song";
            });
            // The redesigned player has a playback-controls group. Keep catalog carousel
            // buttons out of the queue even when their labels also say Next or Previous.
            const group = "[aria-label=PLAYBACK_CONTROLS], [data-testid=PLAYBACK_CONTROLS], #playback-controls, ytmusic-player-bar";
            const candidate = labeled.find(element => element.closest(group) && element.getClientRects().length)
                || legacy;
            const button = candidate?.matches(control) ? candidate : candidate?.querySelector(control);
            return button && !button.closest("[disabled], [aria-disabled=true], [inert]") &&
                button.getClientRects().length ? button : null;
        };
        const media = [...document.querySelectorAll("video, audio")]
            .find(item => item.readyState > 0 && item.currentSrc);
        """

    private static let readPlayback = mediaSelectors + """

        if (!media) return {};
        const metadata = navigator.mediaSession?.metadata;
        return {
            title: bar?.querySelector(".title")?.textContent?.trim() || metadata?.title || "",
            artist: bar?.querySelector(".byline")?.textContent?.trim() || metadata?.artist || "",
            playing: !media.paused && !media.ended,
            clockRate: !media.paused && !media.ended && !media.seeking && media.readyState >= 3
                ? media.playbackRate : 0,
            duration: Number.isFinite(media.duration) ? media.duration : 0,
            position: Number.isFinite(media.currentTime) ? media.currentTime : 0,
            volume: media.volume, muted: media.muted,
            previous: !!queueButton(false), next: !!queueButton(true)
        };
        """

    static let adRules = #"""
        [
          {
            "trigger": {
              "url-filter": ".*",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "css-display-none",
              "selector": "ytmusic-mealbar-promo-renderer, ytmusic-in-player-ad-layout-renderer, ytd-display-ad-renderer, #player-ads"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://doubleclick\\.net/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://[a-z0-9.-]+\\.doubleclick\\.net/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://googlesyndication\\.com/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://[a-z0-9.-]+\\.googlesyndication\\.com/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://googleadservices\\.com/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://[a-z0-9.-]+\\.googleadservices\\.com/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://[a-z0-9.-]+\\.youtube\\.com/api/stats/ads",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://[a-z0-9.-]+\\.youtube\\.com/pagead/",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": "^https?://[a-z0-9.-]+\\.youtube\\.com/ptracking",
              "if-top-url": [
                "^https://music\\.youtube\\.com/"
              ]
            },
            "action": {
              "type": "block"
            }
          }
        ]
        """#
}
