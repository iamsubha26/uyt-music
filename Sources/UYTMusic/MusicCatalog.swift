import Foundation

struct CatalogItem: Identifiable, Codable, Equatable {
    let url: URL
    let title: String
    let subtitle: String
    private let artwork: URL?

    var trustedArtwork: URL? {
        guard let artwork, WebTrust.allowsArtwork(artwork) else { return nil }
        return artwork
    }

    var id: URL { url }
    var isSong: Bool { url.path == "/watch" }
}

struct CatalogSnapshot: Codable, Equatable {
    let title: String
    let items: [CatalogItem]
}

enum MusicCatalog {
    // Read only catalog links and their public display metadata from the already-loaded page.
    static let read = #"""
        const visible = element => element.getClientRects().length > 0 &&
            getComputedStyle(element).visibility !== "hidden";
        const root = [...document.querySelectorAll("ytmusic-browse-response, ytmusic-search-page, main, [role=main]")]
            .filter(visible).pop() || document;
        const containerSelector = "ytmusic-responsive-list-item-renderer, ytmusic-two-row-item-renderer, ytmusic-player-queue-item, [role=listitem], [role=row], article";
        const imageSource = img => {
            if (!img) return null;
            const source = img.getAttribute("data-src") || img.currentSrc || img.getAttribute("src")
                || img.getAttribute("srcset")?.split(",")[0]?.trim().split(/\s+/)[0];
            if (!source) return null;
            const url = new URL(source, location.href);
            return url.protocol === "https:" ? url.href : null;
        };
        const clean = text => (text || "").replace(/\s+/g, " ").trim().slice(0, 500);
        const items = new Map();
        for (const link of root.querySelectorAll("a[href]")) {
            if (items.size >= 120) break;
            if (!visible(link) || link.closest("ytmusic-nav-bar, ytmusic-guide-renderer, nav, [role=navigation], ytmusic-player-bar")) continue;
            const url = new URL(link.href);
            if (url.origin !== location.origin || !["/watch", "/browse", "/playlist"].some(
                path => url.pathname === path || url.pathname.startsWith(path + "/"))) continue;
            if (url.pathname === "/watch" && !url.searchParams.get("v")) continue;
            if (url.pathname === "/playlist" && !url.searchParams.get("list")) continue;
            const row = link.closest(containerSelector);
            const label = link.getAttribute("aria-label");
            const title = clean(link.innerText || link.textContent || link.querySelector("img")?.alt
                || (label !== "Action menu" ? label : ""));
            if (!title) continue;
            let artwork = imageSource(row?.querySelector("img"));
            let parent = link;
            // New catalog layouts place the artwork beside the title rather than inside its link.
            for (let depth = 0; !artwork && parent && depth < 6; depth++, parent = parent.parentElement) {
                artwork = imageSource(parent.querySelector("img"));
                if (artwork || parent === row || parent.querySelectorAll("a[href]").length > 8) break;
            }
            const subtitle = clean(row?.querySelector(".subtitle, .secondary-flex-columns, .byline")?.innerText);
            const key = url.searchParams.get("v") || url.searchParams.get("list") || url.pathname;
            const entry = { url: url.href, title, subtitle, artwork };
            if (!items.has(key) || (!items.get(key).artwork && artwork)) items.set(key, entry);
        }
        const heading = clean(root.querySelector("h1")?.innerText);
        return JSON.stringify({ title: heading, items: [...items.values()] });
        """#
}
