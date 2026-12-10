import SwiftUI

struct NativeCatalogView: View {
    let title: String
    let sections: [CatalogSection]
    let isHome: Bool
    let isLoading: Bool
    let open: (CatalogItem) -> Void
    let openNewReleases: () -> Void
    let showService: () -> Void

    @ViewState private var filter = HomeFilter.all

    private enum HomeFilter: String, CaseIterable {
        case all = "For You"
        case songs = "Songs"
        case albums = "Albums"
        case playlists = "Playlists"
        case artists = "Artists"

        func includes(_ item: CatalogItem) -> Bool {
            switch self {
            case .all: true
            case .songs: item.kind == .song
            case .albums: item.kind == .album || item.kind == .release
            case .playlists: item.kind == .playlist
            case .artists: item.kind == .artist || item.kind == .channel
            }
        }
    }

    private var catalogItems: [CatalogItem] { sections.flatMap(\.items) }

    private var displayedSections: [CatalogSection] {
        guard isHome && filter != .all else { return sections }
        var seen: Set<String> = []
        let items = catalogItems.filter { filter.includes($0) && seen.insert($0.id).inserted }
        return items.isEmpty ? [] : [CatalogSection(
            id: filter.rawValue, title: filter == .artists ? "Artists & channels" : filter.rawValue, items: items
        )]
    }

    private var featured: CatalogItem? {
        guard isHome, filter == .all else { return nil }
        return catalogItems.first { $0.kind == .playlist && $0.trustedArtwork != nil }
            ?? catalogItems.first { $0.kind != .artist && $0.trustedArtwork != nil }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 29) {
                header
                if isLoading {
                    ProgressView("Loading music")
                        .frame(maxWidth: .infinity, minHeight: 240)
                } else if displayedSections.isEmpty {
                    ContentUnavailableView {
                        Label(isHome && filter == .albums ? "No albums in these recommendations" : "No music to show",
                              systemImage: "music.note.list")
                    } actions: {
                        Button("Open in YouTube Music", action: showService)
                            .padding(8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 210)
                } else {
                    if let featured {
                        CatalogSpotlight(item: featured) { open(featured) }
                    }
                    ForEach(displayedSections) { section in
                        CatalogShelf(section: section, open: open)
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)
            .padding(.bottom, 36)
            .frame(maxWidth: 1400, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(colors: [Color(red: 0.103, green: 0.108, blue: 0.157),
                                    Color(red: 0.052, green: 0.068, blue: 0.08)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 38, weight: .bold))
                .tracking(-1.2)
                .accessibilityAddTraits(.isHeader)
            if isHome {
                HStack(spacing: 8) {
                    ForEach(HomeFilter.allCases, id: \.self) { option in
                        Button { filter = option } label: {
                            Text(option.rawValue)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(filter == option ? Color.black : .primary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(filter == option ? uytAccent : .white.opacity(0.075), in: .capsule)
                        }
                        .accessibilityAddTraits(filter == option ? .isSelected : [])
                    }
                    Spacer(minLength: 0)
                    if filter == .albums { newReleasesButton }
                }
            } else if title == "Explore" {
                newReleasesButton
            }
        }
    }

    private var newReleasesButton: some View {
        Button("New Releases", systemImage: "sparkles", action: openNewReleases)
            .font(.callout.weight(.semibold))
            .foregroundStyle(uytAccent)
            .padding(.vertical, 6)
    }
}

private struct CatalogSpotlight: View {
    let item: CatalogItem
    let open: () -> Void

    var body: some View {
        HStack(spacing: 22) {
            VStack(alignment: .leading, spacing: 9) {
                Text("Recommended for you")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(uytAccent)
                Text(item.title)
                    .font(.system(size: 29, weight: .bold))
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                Text(item.subtitle.isEmpty ? item.kind.label : item.subtitle)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
                Button(action: open) {
                    Label(item.kind == .song ? "Play song" : "Open " + item.kind.label.lowercased(),
                          systemImage: item.kind == .song ? "play.fill" : "arrow.right")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(uytAccent, in: .capsule)
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            CatalogArtwork(item: item)
                .frame(width: 150, height: 150)
                .clipShape(.rect(cornerRadius: 15))
                .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(.white.opacity(0.22)) }
                .shadow(color: .black.opacity(0.28), radius: 16, x: 0, y: 8)
        }
        .padding(23)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.12, green: 0.09, blue: 0.27),
                                        Color(red: 0.095, green: 0.20, blue: 0.24)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Ellipse()
                    .fill(.mint.opacity(0.12))
                    .scaleEffect(x: 0.72, y: 1.45)
                    .offset(x: 240, y: -42)
                    .blur(radius: 38)
            }
            .clipShape(.rect(cornerRadius: 21))
        }
        .overlay { RoundedRectangle(cornerRadius: 21).strokeBorder(.white.opacity(0.13)).allowsHitTesting(false) }
    }
}

private struct CatalogShelf: View {
    let section: CatalogSection
    let open: (CatalogItem) -> Void
    @ViewState private var expanded = false

    private var songs: [CatalogItem] { section.items.filter { $0.kind == .song } }
    private var tiles: [CatalogItem] { section.items.filter { $0.kind != .song } }

    private var heading: String {
        if !section.title.isEmpty { return section.title }
        if tiles.isEmpty { return "Songs" }
        if Set(tiles.map(\.kind)).count == 1, songs.isEmpty, let kind = tiles.first?.kind { return kind.label + "s" }
        return "From YouTube Music"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(heading)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if songs.count > 8 {
                    Button(expanded ? "Show fewer" : "Show all") { expanded.toggle() }
                        .font(.callout.weight(.medium))
                        .foregroundStyle(uytAccent)
                        .accessibilityLabel(expanded ? "Show fewer songs in \(heading)" : "Show all songs in \(heading)")
                }
            }

            if !songs.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 245), spacing: 10)], spacing: 7) {
                    ForEach(songs.prefix(expanded ? songs.count : 8)) { item in
                        CatalogSongRow(item: item) { open(item) }
                    }
                }
            }

            if !tiles.isEmpty {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 17) {
                        ForEach(tiles) { item in
                            CatalogTile(item: item) { open(item) }
                        }
                    }
                    .padding(.bottom, 7)
                }
            }
        }
        .onChange(of: section.id) { expanded = false }
    }
}

private struct CatalogTile: View {
    let item: CatalogItem
    let open: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    CatalogArtwork(item: item)
                        .clipShape((item.kind == .artist || item.kind == .channel) ? AnyShape(Circle()) : AnyShape(.rect(cornerRadius: 13)))
                    if hovered {
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.bold))
                            .padding(9)
                            .background(.black.opacity(0.72), in: .circle)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .padding(7)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: 136, height: 136)
                Text(item.title)
                    .font(.headline)
                    .lineLimit(2)
                Text(item.subtitle.isEmpty ? item.kind.label : item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 136, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(item.title), \(item.kind.label)")
        .onHover { hovered = $0 }
    }
}

private struct CatalogSongRow: View {
    let item: CatalogItem
    let play: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: play) {
            HStack(spacing: 10) {
                CatalogArtwork(item: item)
                    .frame(width: 43, height: 43)
                    .clipShape(.rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.body.weight(.medium)).lineLimit(1)
                    Text(item.subtitle.isEmpty ? item.kind.label : item.subtitle)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "play.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(hovered ? uytAccent : .secondary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(.white.opacity(hovered ? 0.105 : 0.046), in: .rect(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Play \(item.title)")
        .onHover { hovered = $0 }
    }
}

private struct CatalogArtwork: View {
    let item: CatalogItem

    var body: some View {
        LinearGradient(colors: [Color(red: 0.23, green: 0.21, blue: 0.39),
                                Color(red: 0.095, green: 0.19, blue: 0.23)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                AsyncImage(url: item.trustedArtwork) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: item.kind.symbol)
                            .font(.title2)
                            .foregroundStyle(uytAccent.opacity(0.69))
                    }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}
