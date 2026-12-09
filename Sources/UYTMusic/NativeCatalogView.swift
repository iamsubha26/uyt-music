import SwiftUI

struct NativeCatalogView: View {
    let title: String
    let items: [CatalogItem]
    let isLoading: Bool
    let open: (CatalogItem) -> Void
    let showService: () -> Void

    private var collections: [CatalogItem] { items.filter { !$0.isSong } }
    private var featuredCollections: [CatalogItem] {
        let withArtwork = collections.filter { $0.trustedArtwork != nil }
        return withArtwork.isEmpty ? Array(collections.prefix(5)) : Array(withArtwork.prefix(10))
    }
    private var songs: [CatalogItem] { items.filter(\.isSong) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 27) {
                Text(title)
                    .font(.system(size: 38, weight: .bold))
                    .tracking(-1.2)
                    .accessibilityAddTraits(.isHeader)

                if isLoading {
                    ProgressView("Loading music")
                        .frame(maxWidth: .infinity, minHeight: 210)
                } else if items.isEmpty {
                    ContentUnavailableView {
                        Label("No music to show", systemImage: "music.note.list")
                    } actions: {
                        Button("Open in YouTube Music", action: showService)
                            .padding(8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 210)
                } else {
                    if !collections.isEmpty, title != "Search Results" { collectionsGrid }
                    if !songs.isEmpty { songsList }
                    if !collections.isEmpty, title == "Search Results" { collectionsGrid }
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: 1320, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(colors: [Color(red: 0.092, green: 0.12, blue: 0.135),
                                    Color(red: 0.052, green: 0.068, blue: 0.08)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private var collectionsGrid: some View {
        VStack(alignment: .leading, spacing: 13) {
            if !songs.isEmpty {
                Text("Collections").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            }
            if songs.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 142, maximum: 220), spacing: 18)],
                          alignment: .leading, spacing: 20) {
                    ForEach(collections.prefix(64)) { item in collectionButton(item) }
                }
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(featuredCollections) { item in
                            collectionButton(item).frame(width: 148)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func collectionButton(_ item: CatalogItem) -> some View {
        Button { open(item) } label: {
            VStack(alignment: .leading, spacing: 8) {
                CatalogArtwork(url: item.trustedArtwork, symbol: "square.stack")
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 12))
                Text(item.title)
                    .font(.headline)
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(item.title)
    }

    private var songsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Songs").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: 1) {
                ForEach(songs) { item in
                    Button { open(item) } label: {
                        HStack(spacing: 13) {
                            CatalogArtwork(url: item.trustedArtwork, symbol: "music.note")
                                .frame(width: 42, height: 42)
                                .clipShape(.rect(cornerRadius: 7))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title).font(.body.weight(.medium)).lineLimit(1)
                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer(minLength: 10)
                            Image(systemName: "play.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(uytAccent)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.035), in: .rect(cornerRadius: 9))
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Play \(item.title)")
                }
            }
        }
    }
}

private struct CatalogArtwork: View {
    let url: URL?
    let symbol: String

    var body: some View {
        Color(red: 0.12, green: 0.20, blue: 0.22)
            .overlay {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: symbol)
                            .font(.title2)
                            .foregroundStyle(uytAccent.opacity(0.62))
                    }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}
