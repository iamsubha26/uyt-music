import AppKit
import SwiftUI
import WebKit

// Resolve the property wrapper on SDKs that also declare a State macro.
typealias ViewState<Value> = SwiftUI.State<Value>

@main
struct UYTMusicApp: App {
    @NSApplicationDelegateAdaptor(PlayerAppDelegate.self) private var appDelegate
    @ViewState private var session = MusicSession()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("UYT Music", id: "main") {
            PlayerWindow(session: session)
                .frame(minWidth: 880, minHeight: 560)
                .onAppear {
                    appDelegate.reopenMainWindow = { openWindow(id: "main") }
                }
        }
        .defaultSize(width: 1240, height: 790)
        .commands {
            CommandMenu("Playback") {
                Button("Show Mini Player") { openWindow(id: "mini-player") }
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                Divider()
                Button(session.playback.playing ? "Pause" : "Play") { session.togglePlay() }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
                Button("Previous Track") { session.skip(forward: false) }
                    .disabled(!session.playback.canGoBack)
                    .keyboardShortcut(.leftArrow, modifiers: [.command, .shift])
                Button("Next Track") { session.skip(forward: true) }
                    .disabled(!session.playback.canGoForward)
                    .keyboardShortcut(.rightArrow, modifiers: [.command, .shift])
            }
        }

        Window("UYT Mini Player", id: "mini-player") {
            MiniPlayer(session: session)
        }
        .defaultSize(width: 448, height: 310)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)

        MenuBarExtra("UYT Music", systemImage: "waveform") {
            Button("Show UYT Music") { openWindow(id: "main") }
            Button("Show Mini Player") { openWindow(id: "mini-player") }
            Divider()
            Button(session.playback.playing ? "Pause" : "Play") { session.togglePlay() }
                .disabled(session.playback.title.isEmpty && session.playback.duration <= 0)
            Button("Previous Track") { session.skip(forward: false) }
                .disabled(!session.playback.canGoBack)
            Button("Next Track") { session.skip(forward: true) }
                .disabled(!session.playback.canGoForward)
            Divider()
            Button("Quit UYT Music") { NSApplication.shared.terminate(nil) }
        }
    }
}

@MainActor
final class PlayerAppDelegate: NSObject, NSApplicationDelegate {
    var reopenMainWindow: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let application = notification.object as? NSApplication else { return }
        if application.activationPolicy() != .regular {
            application.setActivationPolicy(.regular)
        }
        if let iconFile = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
           let iconURL = Bundle.main.url(forResource: iconFile, withExtension: nil),
           let icon = NSImage(contentsOf: iconURL) {
            application.applicationIconImage = icon
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard !hasVisibleWindows, let reopenMainWindow else { return true }
        reopenMainWindow()
        return false
    }
}

let uytAccent = Color(red: 0.55, green: 0.92, blue: 0.78)

struct PlayerWindow: View {
    let session: MusicSession
    @ViewState private var query = ""
    @FocusState private var searchFocused: Bool
    @Environment(\.openWindow) private var openWindow
    @ViewState private var showingPasskeyOptions = false
    @ViewState private var showingVisualizer = false
    @ViewState private var audioMeter = AudioWaveMeter()
    @ViewState private var visualizerSync = false
    @ViewState private var syncAttempt = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct CaptureRequest: Equatable {
        let active: Bool
        let attempt: Int
    }

    private var captureRequest: CaptureRequest {
        CaptureRequest(active: visualizerSync && !reduceMotion && session.playback.playing
                       && !session.playback.muted && session.playback.volume > 0,
                       attempt: syncAttempt)
    }

    private func enableAudioSync() {
        visualizerSync = true
        syncAttempt += 1
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if !showingVisualizer {
                    PlayerSidebar(session: session)
                    Divider()
                }
                VStack(spacing: 0) {
                    header
                    ZStack {
                        MusicWebView(webView: session.webView)
                            .accessibilityHidden(showingVisualizer || !session.serviceVisible)
                            .allowsHitTesting(!showingVisualizer && session.serviceVisible)
                        if showingVisualizer {
                            ExpandedVisualizer(playback: session.playback, audioMeter: audioMeter,
                                               enableAudioResponse: enableAudioSync,
                                               usePlaybackSync: { visualizerSync = false }, syncing: visualizerSync)
                        } else if let error = session.pageError {
                            ContentUnavailableView {
                                Label("YouTube Music couldn’t load", systemImage: "wifi.exclamationmark")
                            } description: {
                                Text(error)
                            } actions: {
                                Button("Try Again", action: session.reload)
                                Button("Back to Music", action: session.returnToMusic)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.background)
                        } else if !session.serviceVisible {
                            NativeCatalogView(
                                title: session.catalogTitle,
                                sections: session.catalog?.sections ?? [],
                                isHome: session.selectedPage == .home,
                                isLoading: session.catalogLoading,
                                open: session.openCatalogItem,
                                openNewReleases: session.openNewReleases,
                                showService: { session.showService = true }
                            )
                            .id(session.catalogTitle)
                        } else if session.loading {
                            ProgressView("Loading YouTube Music")
                                .padding(24)
                                .background(.regularMaterial, in: .rect(cornerRadius: 14))
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            TransportBar(session: session, showingVisualizer: showingVisualizer,
                         toggleVisualizer: { showingVisualizer.toggle() },
                         audioMeter: audioMeter, syncing: visualizerSync)
        }
        .buttonStyle(SpringButtonStyle())
        .preferredColorScheme(.dark)
        .tint(uytAccent)
        .task(id: captureRequest) {
            await audioMeter.update(active: captureRequest.active)
        }
        .onDisappear { Task { await audioMeter.update(active: false) } }
        .task {
            session.startMonitoring()
            session.requestCatalogSync()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            session.requestCatalogSync()
        }
        .onChange(of: session.showService) {
            if !session.showService { session.requestCatalogSync() }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button("Back", systemImage: "chevron.left", action: session.goBack)
                .disabled(!session.canGoBack)
                .help("Go back")
            Button("Forward", systemImage: "chevron.right", action: session.goForward)
                .disabled(!session.canGoForward)
                .help("Go forward")
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search YouTube Music", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .onSubmit {
                        showingVisualizer = false
                        session.search(query)
                    }
                if !query.isEmpty {
                    Button("Clear Search", systemImage: "xmark.circle.fill") { query = "" }
                }
            }
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 8))
            .frame(maxWidth: 360)
            Spacer()
            Button("Show Mini Player", systemImage: "pip") { openWindow(id: "mini-player") }
                .help("Show Mini Player (⇧⌘M)")
            Button(showingVisualizer ? "Show Catalog" : "Expand Visualizer",
                   systemImage: showingVisualizer ? "rectangle.compress.vertical" : "waveform") {
                showingVisualizer.toggle()
            }
            .foregroundStyle(showingVisualizer ? uytAccent : Color.primary)
            .keyboardShortcut("v", modifiers: [.command, .shift])
            .help(showingVisualizer ? "Show catalog" : "Expand visualizer")
            .contextMenu {
                Button(visualizerSync ? "Use Playback Sync" : "Use Audio Response (Requires Permission)") {
                    if visualizerSync { visualizerSync = false }
                    else { enableAudioSync() }
                }
            }
            Button(session.serviceVisible ? "Return to Native Catalog" : "YouTube Music Account and Queue",
                   systemImage: session.serviceVisible ? "square.grid.2x2" : "list.bullet.rectangle") {
                showingVisualizer = false
                if session.currentURL?.host == "accounts.google.com" { session.returnToMusic() }
                else { session.showService.toggle() }
            }
            .help(session.serviceVisible ? "Return to native catalog" : "Open account, queue, and service settings")
            Button("Account Help", systemImage: "person.crop.circle") { showingPasskeyOptions.toggle() }
                .help("Google passkey sign-in in Safari")
                .popover(isPresented: $showingPasskeyOptions, arrowEdge: .bottom) {
                    PasskeyOptions()
                }
            Button("Focus Search", systemImage: "magnifyingglass") {
                showingVisualizer = false
                searchFocused = true
            }
                .keyboardShortcut("l")
                .help("Focus search")
        }
        .labelStyle(.iconOnly)
        .padding(.horizontal, 26)
        .frame(height: 62)
        .background(Color(red: 0.092, green: 0.12, blue: 0.135))
    }
}

struct MusicWebView: NSViewRepresentable {
    let webView: WKWebView
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ view: WKWebView, context: Context) {}
}

struct PlayerSidebar: View {
    let session: MusicSession

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "waveform")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 36, height: 36)
                    .background(uytAccent, in: .rect(cornerRadius: 10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("UYT Music").font(.title3.bold())
                    Text("YouTube Music").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 20)
            ForEach(LibraryPage.allCases, id: \.self) { page in
                let selected = session.selectedPage == page
                Button { session.open(page) } label: {
                    Label(page.rawValue, systemImage: page.icon)
                        .font(.system(.body, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? uytAccent : Color.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(.white.opacity(selected ? 0.09 : 0), in: .rect(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
            if session.blockedAds, let filterError = session.filterError {
                Text(filterError).font(.caption).foregroundStyle(.secondary)
            }
            Toggle("Block ads", isOn: Binding(
                get: { session.blockedAds },
                set: session.setBlocking
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
            .help("Filter ad requests and promotions. Changing this setting reloads YouTube Music.")
        }
        .padding(16)
        .frame(width: 188)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
    }
}
