import AppKit
import SwiftUI

struct PasskeyOptions: View {
    @ViewState private var couldNotOpenSafari = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Passkey Sign-In").font(.headline)
            Text("Google passkeys from Apple Passwords are available in Safari. To sign in inside UYT Music, choose Try another way on Google’s sign-in page. Safari sign-in stays in Safari.")
                .foregroundStyle(.secondary)
            if couldNotOpenSafari {
                Text("Safari couldn’t open. Visit music.youtube.com directly in Safari.")
                    .foregroundStyle(.secondary)
            }
            Button(action: openSafari) {
                Text("Open YouTube Music in Safari")
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(uytAccent.opacity(0.16), in: .rect(cornerRadius: 7))
            }
            .foregroundStyle(uytAccent)
        }
        .padding(15)
        .frame(width: 290, alignment: .leading)
    }

    private func openSafari() {
        couldNotOpenSafari = false
        let workspace = NSWorkspace.shared
        guard let safari = workspace.urlForApplication(withBundleIdentifier: "com.apple.Safari") else {
            couldNotOpenSafari = true
            return
        }
        let music = URL(string: "https://music.youtube.com/")!
        Task { @MainActor in
            do {
                _ = try await workspace.open([music], withApplicationAt: safari, configuration: .init())
            } catch {
                couldNotOpenSafari = true
            }
        }
    }
}
