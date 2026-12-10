import Foundation

enum CatalogKind: String, Codable, Equatable {
    case song, album, playlist, artist, channel, release, podcast

    var label: String {
        switch self {
        case .song: "Song"
        case .album: "Album"
        case .playlist: "Playlist"
        case .artist: "Artist"
        case .channel: "Channel"
        case .release: "Release"
        case .podcast: "Podcast"
        }
    }

    var symbol: String {
        switch self {
        case .song: "music.note"
        case .album, .release: "opticaldisc"
        case .playlist: "music.note.list"
        case .artist, .channel: "person.fill"
        case .podcast: "mic.fill"
        }
    }
}

struct CatalogItem: Identifiable, Codable, Equatable {
    let id: String
    let url: URL
    let title: String
    let subtitle: String
    let kind: CatalogKind
    private let artwork: URL?

    var trustedArtwork: URL? {
        guard let artwork, WebTrust.allowsArtwork(artwork) else { return nil }
        return artwork
    }
}

struct CatalogSection: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let items: [CatalogItem]
}

struct CatalogSnapshot: Codable, Equatable {
    let title: String
    let sections: [CatalogSection]

    var isEmpty: Bool { sections.allSatisfy(\.items.isEmpty) }
}

enum MusicCatalog {
    // A document-local revision signals rendered feed changes without reloading playback.
    static let revision = #"""
        if (!globalThis.uytCatalogRevision) {
            let revision = 0;
            const excluded = "nav, aside, [role=navigation], ytmusic-nav-bar, ytmusic-guide-renderer, " +
                "ytmusic-player, ytmusic-player-bar, ytmusic-player-page, [role=dialog], " +
                "[aria-label=PLAYBACK_CONTROLS], video, audio";
            const relevant = "a[href], img, h1, h2, h3, [role=heading]";
            const outsidePlayer = node => node.nodeType === Node.ELEMENT_NODE && !node.closest(excluded);
            const changesFeed = record => {
                if (!outsidePlayer(record.target)) return false;
                if (record.type === "attributes") {
                    return record.target.matches(relevant) || !!record.target.querySelector(relevant);
                }
                return record.target.matches(relevant) ||
                    [...record.addedNodes, ...record.removedNodes].some(node =>
                        outsidePlayer(node) && (node.matches(relevant) || !!node.querySelector(relevant)));
            };
            const observer = new MutationObserver(records => {
                if (records.some(changesFeed)) revision++;
            });
            observer.observe(document, {
                subtree: true, childList: true, attributes: true,
                attributeFilter: ["href", "src", "srcset", "data-src", "hidden", "aria-hidden"]
            });
            globalThis.uytCatalogRevision = () => revision;
        }
        return globalThis.uytCatalogRevision();
        """#

    // Preserve feed order and shelf boundaries from the authenticated Music page.
    static let read = #"""
        const chrome = "nav, aside, [role=navigation], ytmusic-nav-bar, ytmusic-guide-renderer, " +
                       "ytmusic-mini-guide-renderer, ytmusic-player-bar, ytmusic-player-page, [role=dialog]";
        const rowSelector = "ytmusic-responsive-list-item-renderer, ytmusic-two-row-item-renderer, " +
                            "ytmusic-card-shelf-renderer, [role=listitem], [role=row], article";
        const headingSelector = "h2, h3, [role=heading][aria-level='2'], [role=heading][aria-level='3']";
        const clean = text => (text || "").replace(/\s+/g, " ").trim().slice(0, 300);
        const visible = element => element.getClientRects().length > 0 &&
            getComputedStyle(element).visibility !== "hidden" &&
            !element.closest("[aria-hidden=true], [hidden], " + chrome);

        function imageSource(image) {
            if (!image) return null;
            const candidate = image.currentSrc || image.getAttribute("data-src") ||
                image.getAttribute("src") || image.getAttribute("srcset")?.split(",")[0]?.trim().split(/\s+/)[0];
            if (!candidate) return null;
            try {
                const url = new URL(candidate, location.href);
                return url.protocol === "https:" ? url.href : null;
            } catch { return null; }
        }

        function destination(link, shelfTitle) {
            let url;
            try { url = new URL(link.href, location.href); }
            catch { return null; }
            if (url.origin !== location.origin) return null;
            const path = url.pathname;
            const video = url.searchParams.get("v");
            const list = url.searchParams.get("list");
            if (path === "/watch" && video) return { url, kind: "song", id: "song:" + video };
            if (path === "/playlist" && list) {
                return list.startsWith("OLAK5uy")
                    ? { url, kind: "album", id: "album:" + list }
                    : { url, kind: "playlist", id: "playlist:" + list };
            }
            if (/^\/(channel|artist)\//.test(path) || /^\/browse\/UC[\w-]+$/.test(path)) {
                const kind = path.startsWith("/artist/") || /artist/i.test(shelfTitle) ? "artist" : "channel";
                return { url, kind, id: "artist:" + path.split("/").pop() };
            }
            if (/^\/browse\/MPREb/.test(path)) return { url, kind: "album", id: "album:" + path };
            if (/^\/browse\/VL[\w-]+$/.test(path)) {
                const id = path.slice(10);
                const kind = id.startsWith("OLAK5uy") ? "album" : "playlist";
                return { url, kind, id: kind + ":" + id };
            }
            if (/^\/podcast\//.test(path) || /^\/browse\/MPSP/.test(path)) {
                return { url, kind: "podcast", id: "podcast:" + path };
            }
            return null;
        }

        function itemContext(link) {
            const row = link.closest(rowSelector);
            let image = imageSource(link.querySelector("img") || row?.querySelector("img"));
            let enclosing = row;
            // The modern layout places a cover link and a title link beside each other.
            for (let node = link.parentElement, depth = 0; !image && node && depth < 5; node = node.parentElement, depth++) {
                if (node.querySelector(headingSelector) || node.querySelectorAll("a[href]").length > 7) break;
                const images = node.querySelectorAll("img");
                if (images.length === 1) {
                    image = imageSource(images[0]);
                    if (image) enclosing ||= node;
                }
            }
            const subtitle = clean(enclosing?.querySelector(
                ".subtitle, .secondary-flex-columns, .byline, [class*=subtitle], [data-testid*=subtitle]"
            )?.innerText);
            return { image, subtitle, row: enclosing };
        }

        let batch = { title: "", entries: new Map() };
        const batches = [batch];
        const albumCredits = new Map();
        let count = 0;
        for (const element of document.querySelectorAll(headingSelector + ", a[href]")) {
            if (!visible(element)) continue;
            if (element.matches(headingSelector)) {
                const title = clean(element.innerText || element.textContent);
                if (title && title !== batch.title && !element.closest(rowSelector)) {
                    if (batch.entries.size === 0) batch.title = title;
                    else if (batches.length < 24) {
                        batch = { title, entries: new Map() };
                        batches.push(batch);
                    } else break;
                }
                continue;
            }
            const target = destination(element, batch.title);
            if (!target) continue;
            const { image, subtitle, row } = itemContext(element);
            const credit = target.kind !== "song" && row && !element.querySelector("img") &&
                [...row.querySelectorAll("a[href]")].some(link => link.pathname === "/watch");
            if (credit && (target.kind !== "album" || location.pathname !== "/")) continue;
            if (target.kind === "album" && /^\s*(single|ep)(?:\s|[·•]|$)/i.test(subtitle)) {
                target.kind = "release";
            }

            const label = clean(element.getAttribute("aria-label"));
            const text = clean(element.innerText || element.textContent);
            const imageTitle = clean(element.querySelector("img")?.alt || element.title);
            const title = text || imageTitle || (label !== "Action menu" ? label : "");
            if (credit) {
                if (title && albumCredits.size < 24 && !albumCredits.has(target.id)) {
                    albumCredits.set(target.id, {
                        url: target.url.href, id: target.id, title, kind: target.kind, subtitle: "", artwork: null
                    });
                }
                continue;
            }
            if (!title && !image) continue;
            let artwork = image;
            const videoID = target.url.searchParams.get("v");
            if (!artwork && target.kind === "song" && /^[\w-]{11}$/.test(videoID || "")) {
                artwork = "https://i.ytimg.com/vi/" + videoID + "/mqdefault.jpg";
            }
            const prior = batch.entries.get(target.id);
            if (prior) {
                if (text && !prior.hasText) {
                    prior.title = text;
                    prior.url = target.url.href;
                    prior.hasText = true;
                } else if (!prior.title && title) prior.title = title;
                if (!prior.artwork && artwork) prior.artwork = artwork;
                if (!prior.subtitle && subtitle) prior.subtitle = subtitle;
                if (prior.kind === "album" && target.kind === "release") prior.kind = target.kind;
                continue;
            }
            if (batch.entries.size >= 28 || count >= 220) continue;
            count++;
            batch.entries.set(target.id, {
                url: target.url.href, id: target.id, title, kind: target.kind,
                subtitle, artwork, hasText: !!text
            });
        }

        const catalogIDs = new Set(batches.flatMap(batch => [...batch.entries.keys()]));
        for (const id of catalogIDs) albumCredits.delete(id);
        if (albumCredits.size) batches.push({ title: "Albums from recommended songs", entries: albumCredits });

        const headings = [...document.querySelectorAll("h1, [role=heading][aria-level='1']")];
        const title = clean(headings.find(visible)?.innerText);
        const sectionKeys = new Map();
        const sections = batches.flatMap(batch => {
            const items = [...batch.entries.values()].filter(entry => entry.title);
            if (!items.length) return [];
            const key = batch.title || "catalog";
            const occurrence = sectionKeys.get(key) || 0;
            sectionKeys.set(key, occurrence + 1);
            return [{ id: key + ":" + occurrence, title: batch.title, items }];
        });
        return JSON.stringify({ title, sections });
        """#
}
