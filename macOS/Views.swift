import SwiftUI

enum SidebarItem: Hashable {
    case search, radio, favorites, liked, nowPlaying, playlist(UUID), libArtist(String), libAlbum(String, String)
}

// MARK: - Kirjaston artisti-/albumi-näkymä

struct LibraryTracksView: View {
    let artist: String
    let album: String?
    @Environment(Library.self) private var library
    @Environment(Player.self) private var player

    var body: some View {
        let match = library.tree.first { $0.name == artist }
        let tracks: [Track] = album == nil
            ? (match?.tracks ?? [])
            : (match?.albums.first { $0.title == album }?.tracks ?? [])
        if tracks.isEmpty {
            ContentUnavailableView("Ei kappaleita", systemImage: "books.vertical", description: Text("Tämä kohta on tyhjä kirjastossa."))
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    if let u = tracks.first?.thumbnailURL {
                        AsyncImage(url: u) { $0.resizable().scaledToFill() } placeholder: { Rectangle().fill(.quaternary) }
                            .frame(width: 90, height: 90).clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(album ?? artist).font(.title.bold()).lineLimit(2)
                        Text(album == nil ? "Kaikki kirjaston kappaleet" : artist).foregroundStyle(.secondary)
                        Text("\(tracks.count) kappaletta").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { player.play(tracks) } label: { Label("Soita", systemImage: "play.fill") }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
                TrackList(tracks: tracks)
            }
        }
    }
}

// MARK: - Nyt soi

struct NowPlayingView: View {
    @Environment(Player.self) private var player

    var body: some View {
        if let t = player.current {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 20) {
                    AsyncImage(url: t.thumbnailURL) { $0.resizable().scaledToFill() } placeholder: { Rectangle().fill(.quaternary) }
                        .frame(width: 170, height: 170)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NYT SOI").font(.caption).foregroundStyle(.secondary)
                        Text(t.title).font(.title.bold()).lineLimit(3)
                        if t.isLive, let s = player.liveSong { Label(s, systemImage: "music.note").font(.title3.weight(.medium)).foregroundStyle(.tint) }
                        if let a = t.artist { Text(a).font(.title3).foregroundStyle(.secondary) }
                        if let al = t.albumTitle { Text("Julkaisu: \(al)").foregroundStyle(.secondary) }
                        Text("Lähde: \(t.sourceLabel)").foregroundStyle(.secondary)
                        if let l = t.license { Text("Lisenssi: \(l)").font(.callout).foregroundStyle(.secondary) }
                        if let p = t.detailsURL {
                            Link(destination: p) { Label("Avaa lähdesivu", systemImage: "safari") }.padding(.top, 4)
                        }
                    }
                    Spacer()
                }
                .padding()
                Divider()
                Text("Soittojono").font(.headline).padding([.horizontal, .top])
                TrackList(tracks: player.queue)
            }
            .navigationTitle("Nyt soi")
        } else {
            ContentUnavailableView("Ei soitettavaa", systemImage: "waveform", description: Text("Valitse kappale hausta, suosikeista tai soittolistalta."))
        }
    }
}

// MARK: - Päänäkymä

struct ContentView: View {
    @Environment(Library.self) private var library
    @Environment(Player.self) private var player
    @State private var selection: SidebarItem? = .search
    @State private var showNew = false
    @State private var newName = ""
    @State private var renaming: Playlist?
    @State private var renameText = ""

    var body: some View {
        VStack(spacing: 0) {
            NavigationSplitView {
                List(selection: $selection) {
                    LogoHeader(height: 48)
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                        .selectionDisabled()
                    Label("Haku", systemImage: "magnifyingglass").tag(SidebarItem.search)
                    Label("Nettiradio", systemImage: "dot.radiowaves.left.and.right").tag(SidebarItem.radio)
                    Label("Nyt soi", systemImage: "waveform").tag(SidebarItem.nowPlaying)
                    Label("Suosikit", systemImage: "heart").tag(SidebarItem.favorites)
                    Label("Tykätyt", systemImage: "hand.thumbsup").tag(SidebarItem.liked)
                    Section("Kirjasto") {
                        if library.tree.isEmpty {
                            Text("Suosikkeihin lisätyt kappaleet ja albumit näkyvät tässä artisteittain ja albumeittain.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(library.tree) { a in
                            DisclosureGroup {
                                ForEach(a.albums) { al in
                                    DisclosureGroup {
                                        ForEach(Array(al.tracks.enumerated()), id: \.offset) { i, t in
                                            Button { player.play(al.tracks, start: i) } label: {
                                                Label(t.title, systemImage: player.current?.id == t.id ? "speaker.wave.2.fill" : "music.note")
                                                    .lineLimit(1).font(.callout)
                                            }
                                            .buttonStyle(.plain)
                                            .contextMenu { TrackMenu(track: t) { player.play(al.tracks, start: i) } }
                                        }
                                    } label: {
                                        Label(al.title, systemImage: "opticaldisc").lineLimit(1)
                                            .tag(SidebarItem.libAlbum(a.name, al.title))
                                            .contextMenu {
                                                Button("Poista albumi kirjastosta", role: .destructive) { library.setFavorites(al.tracks, on: false) }
                                            }
                                    }
                                }
                            } label: {
                                Label(a.name, systemImage: "music.mic").lineLimit(1)
                                    .tag(SidebarItem.libArtist(a.name))
                                    .contextMenu {
                                        Button("Poista artisti kirjastosta", role: .destructive) { library.setFavorites(a.albums.flatMap { $0.tracks }, on: false) }
                                    }
                            }
                        }
                    }
                    Section("Soittolistat") {
                        if library.userPlaylists.isEmpty {
                            Text("Luo lista + -painikkeella tai kappaleen oikean painikkeen valikosta.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(library.userPlaylists) { p in
                            Label(p.name, systemImage: "music.note.list")
                                .tag(SidebarItem.playlist(p.id))
                                .contextMenu {
                                    Button("Nimeä uudelleen…") { renameText = p.name; renaming = p }
                                    Button("Poista soittolista", role: .destructive) {
                                        if selection == .playlist(p.id) { selection = .search }
                                        library.delete(p.id)
                                    }
                                }
                        }
                    }
                }
                .navigationSplitViewColumnWidth(min: 180, ideal: 210)
                .toolbar {
                    ToolbarItem { Button { newName = ""; showNew = true } label: { Image(systemName: "plus") }.help("Uusi soittolista") }
                }
            } detail: {
                switch selection {
                case .radio: RadioView()
                case .favorites: FavoritesView()
                case .liked: LikedView()
                case .nowPlaying: NowPlayingView()
                case .playlist(let id): PlaylistView(id: id, onDeleted: { selection = .search })
                case .libArtist(let a): LibraryTracksView(artist: a, album: nil)
                case .libAlbum(let a, let al): LibraryTracksView(artist: a, album: al)
                default: SearchView()
                }
            }
            Divider()
            PlayerBar(onShowNowPlaying: { selection = .nowPlaying })
        }
        .alert("Uusi soittolista", isPresented: $showNew) {
            TextField("Nimi", text: $newName)
            Button("Luo") { selection = .playlist(library.createPlaylist(name: newName).id) }
            Button("Peruuta", role: .cancel) {}
        }
        .onChange(of: library.newPlaylistTracks) { _, tracks in if tracks != nil { newName = "" } }
        .alert("Uusi soittolista", isPresented: Binding(get: { library.newPlaylistTracks != nil }, set: { if !$0 { library.newPlaylistTracks = nil } })) {
            TextField("Nimi", text: $newName)
            Button("Luo") {
                // Näkymä pysyy paikallaan, jotta samasta hausta voi jatkaa kappaleiden lisäämistä
                if let t = library.newPlaylistTracks { library.createPlaylist(name: newName, tracks: t) }
                library.newPlaylistTracks = nil
            }
            Button("Peruuta", role: .cancel) { library.newPlaylistTracks = nil }
        } message: {
            Text(library.newPlaylistTracks.map { $0.count == 1 ? "Lisätään: \($0[0].title)" : "Lisätään \($0.count) kappaletta" } ?? "")
        }
        .alert("Nimeä uudelleen", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nimi", text: $renameText)
            Button("Tallenna") { if let r = renaming { library.rename(r.id, to: renameText) }; renaming = nil }
            Button("Peruuta", role: .cancel) { renaming = nil }
        }
    }
}

// MARK: - Haku

struct SearchView: View {
    @State private var query = ""
    @State private var genre = ""   // valittu tyyli (hakusana), jonka sisältä haetaan
    @State private var source: MusicSource = AppSettings.defaultSource
    @State private var scope: SearchScope = .all
    @State private var items: [ArchiveItem] = []
    @State private var tracks: [Track] = []
    @State private var page = 1
    @State private var loading = false
    @State private var canMore = false
    @State private var notes: [String] = []
    @State private var requestID = 0

    private let genres = ["Blues", "Jazz", "Klassinen", "Rock", "Folk", "Elektroninen", "Hip hop", "Ambient", "Suomi", "Podcast"]
    private let genreQueries = ["Blues": "blues", "Jazz": "jazz", "Klassinen": "classical", "Rock": "rock", "Folk": "folk",
                                "Elektroninen": "electronic", "Hip hop": "hip hop", "Ambient": "ambient", "Suomi": "finnish", "Podcast": "podcast"]

    var body: some View {
        NavigationStack {
            List {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(genres, id: \.self) { g in
                            let term = genreQueries[g] ?? g
                            Button(g) { genre = (genre == term) ? "" : term; Task { await run(reset: true) } }
                                .buttonStyle(.bordered)
                                .tint(genre == term ? Color.accentColor : Color.secondary)
                        }
                    }
                }
                .listRowSeparator(.hidden)

                Picker("Etsi", selection: $scope) {
                    ForEach(SearchScope.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 320, alignment: .leading)
                .listRowSeparator(.hidden)
                .onChange(of: scope) { _, _ in if !query.isEmpty { Task { await run(reset: true) } } }

                Picker("Lähde", selection: $source) {
                    ForEach(MusicSource.searchable) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: 320, alignment: .leading)
                .onChange(of: source) { _, _ in Task { await run(reset: true) } }

                ForEach(notes, id: \.self) { Text($0).font(.caption).foregroundStyle(.orange) }

                if scope == .title {
                    songSection
                    albumSection
                } else {
                    albumSection
                    songSection
                }

                if loading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if canMore {
                    Button("Näytä lisää") { Task { await run(reset: false) } }
                        .frame(maxWidth: .infinity)
                } else if items.isEmpty && tracks.isEmpty && notes.isEmpty {
                    Text("Ei tuloksia.").foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .navigationTitle(genre.isEmpty ? (query.isEmpty ? "Suosituimmat" : "Haku: \(query)") : "\(SearchModel.genreName(genre)): \(query.isEmpty ? "suosituimmat" : query)")
            .navigationDestination(for: ArchiveItem.self) { ItemDetailView(item: $0) }
            .searchable(text: $query, prompt: !genre.isEmpty ? "Hae tyylistä: \(SearchModel.genreName(genre))" : scope == .artist ? "Bändin tai artistin nimi" : scope == .title ? "Biisin nimi" : "Hae artistia, kappaletta tai aihetta")
            .onSubmit(of: .search) { Task { await run(reset: true) } }
            .task { if items.isEmpty && tracks.isEmpty { await run(reset: true) } }
        }
    }

    @ViewBuilder private var albumSection: some View {
        if !items.isEmpty {                
                    Section(query.isEmpty ? "Albumit" : scope == .title ? "Julkaisut, joiden nimessä haku" : scope == .artist ? "Albumit" : "Albumit – artistin omat ensin") {
                        ForEach(items) { item in
                            NavigationLink(value: item) {
                                HStack(spacing: 12) {
                                    AsyncImage(url: item.thumbnailURL) { img in
                                        img.resizable().scaledToFill()
                                    } placeholder: {
                                        Rectangle().fill(.quaternary).overlay(Image(systemName: "music.note").foregroundStyle(.secondary))
                                    }
                                    .frame(width: 56, height: 56)
                                    .overlay(alignment: .bottomTrailing) {
                                        Image(systemName: "opticaldisc.fill").font(.caption2)
                                            .padding(3).background(.ultraThinMaterial, in: Circle()).padding(2)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text("ALBUMI").font(.caption2.bold()).foregroundStyle(.tint)
                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                .background(Color.accentColor.opacity(0.18), in: Capsule())
                                            Text(item.title).lineLimit(1)
                                        }
                                        let sub = [item.creator, item.trackCount.map { "\($0) kappaletta" }, item.sourceLabel]
                                            .compactMap { $0 }.joined(separator: " · ")
                                        Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                        }
    }

    @ViewBuilder private var songSection: some View {
        if !tracks.isEmpty {                
                    Section(source == .radio ? "Nettiradiot" : "Yksittäiset kappaleet") {
                        ForEach(Array(tracks.enumerated()), id: \.offset) { i, _ in
                            TrackRowView(tracks: tracks, index: i)
                        }
                    }
                        }
    }

    private func run(reset: Bool) async {
        requestID += 1
        let myID = requestID
        if reset { page = 1; items = []; tracks = []; notes = [] } else { page += 1 }
        loading = true
        let targets: [MusicSource] = source == .all ? MusicSource.combined : [source]
        let q = query
        let g = genre
        let p = page
        let sc = scope

        var results: [(MusicSource, Batch?, String?)] = []
        await withTaskGroup(of: (MusicSource, Batch?, String?).self) { group in
            for s in targets {
                group.addTask {
                    do { return (s, try await SourcesAPI.fetch(s, query: q, genre: g, scope: sc, page: p), nil) }
                    catch {
                        if error is CancellationError || (error as? URLError)?.code == .cancelled { return (s, nil, nil) }
                        return (s, nil, "\(s.shortTitle): \(error.localizedDescription)")
                    }
                }
            }
            for await r in group { results.append(r) }
        }
        guard myID == requestID else { return }   // uudempi haku on jo käynnissä
        loading = false

        // Järjestä tulokset lähteiden määrittelyjärjestykseen ja sekoita kappaleet vuorotellen
        if g == "finnish" && source != .archive && reset { notes.append("Suomi-rajaus koskee vain Internet Archivea: muut lähteet eivät kerro musiikin kieltä.") }
        let ordered = targets.compactMap { s in results.first(where: { $0.0 == s }) }
        var more = false
        var lists: [[Track]] = []
        for (_, batch, err) in ordered {
            if let err { notes.append(err) }
            guard let batch else { continue }
            items += batch.items
            lists.append(batch.tracks)
            if batch.full { more = true }
        }
        items = SearchRanking.rank(items, query: q)
        var known = Set(tracks.map { $0.id })
        var i = 0
        while lists.contains(where: { i < $0.count }) {
            for l in lists where i < l.count {
                if known.insert(l[i].id).inserted { tracks.append(l[i]) }
            }
            i += 1
        }
        tracks = SearchRanking.rank(tracks, query: q)
        canMore = more
    }
}

// MARK: - Yksittäinen julkaisu

struct ItemDetailView: View {
    let item: ArchiveItem
    @Environment(Player.self) private var player
    @Environment(Library.self) private var library
    @State private var detail: ItemDetail?
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                AsyncImage(url: item.thumbnailURL) { $0.resizable().scaledToFill() } placeholder: { Rectangle().fill(.quaternary) }
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title).font(.title2.bold()).lineLimit(2)
                    if let c = item.creator { Text(c).foregroundStyle(.secondary) }
                    if let l = detail?.licenseURL { Link("Lisenssi", destination: l).font(.caption) }
                    else { Text("Lähde: \(item.sourceLabel)").font(.caption).foregroundStyle(.secondary) }
                    if let tracks = detail?.tracks, !tracks.isEmpty {
                        HStack {
                            Button { player.play(tracks) } label: { Label("Soita kaikki", systemImage: "play.fill") }
                                .buttonStyle(.borderedProminent)
                            let allFav = library.allFavorite(tracks)
                            Button { library.setFavorites(tracks, on: !allFav) } label: {
                                Label(allFav ? "Albumi suosikeissa" : "Lisää albumi suosikkeihin", systemImage: allFav ? "heart.fill" : "heart")
                            }
                            .tint(allFav ? .pink : nil)
                            AddToPlaylistMenu(tracks: tracks, title: "Lisää kaikki soittolistalle").fixedSize()
                        }
                    }
                }
                Spacer()
            }
            .padding()
            Divider()
            if loading { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            else if let error { Text(error).foregroundStyle(.red).padding() }
            else if let tracks = detail?.tracks, !tracks.isEmpty { TrackList(tracks: tracks) }
            else { Text("Tässä julkaisussa ei ole soitettavia MP3-kappaleita.").foregroundStyle(.secondary).padding() }
        }
        .navigationTitle(item.title)
        .task {
            do {
                if item.source == "audius" {
                    detail = try await SourcesAPI.audiusAlbum(id: String(item.id.dropFirst("audius:".count)), title: item.title, artist: item.creator)
                } else {
                    detail = try await ArchiveAPI.details(id: item.id)
                }
            }
            catch {
                if !(error is CancellationError || (error as? URLError)?.code == .cancelled) {
                    self.error = "Lataus epäonnistui: \(error.localizedDescription)"
                }
            }
            loading = false
        }
    }
}

// MARK: - Suosikit ja soittolistat

struct LikedView: View {
    @Environment(Library.self) private var library
    @Environment(Player.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Tykätyt").font(.title.bold())
                Spacer()
                if !library.likedTracks.isEmpty {
                    Button { player.play(library.likedTracks) } label: { Label("Soita", systemImage: "play.fill") }
                        .buttonStyle(.borderedProminent)
                }
            }.padding()
            if library.likedTracks.isEmpty {
                ContentUnavailableView("Ei tykkäyksiä", systemImage: "hand.thumbsup", description: Text("Tykkää kappaleesta hiiren oikealla painikkeella."))
            } else {
                TrackList(tracks: library.likedTracks)
            }
        }
    }
}

struct FavoritesView: View {
    @Environment(Library.self) private var library
    @Environment(Player.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Suosikit").font(.title.bold())
                Spacer()
                if !library.favorites.isEmpty {
                    Button { player.play(library.favorites) } label: { Label("Soita", systemImage: "play.fill") }
                        .buttonStyle(.borderedProminent)
                }
            }.padding()
            if library.favorites.isEmpty {
                ContentUnavailableView("Ei suosikkeja", systemImage: "heart", description: Text("Lisää kappale suosikiksi hiiren oikealla painikkeella."))
            } else {
                TrackList(tracks: library.favorites, onDelete: { library.removeFavorites(at: $0) })
            }
        }
    }
}

struct PlaylistView: View {
    let id: UUID
    @State private var confirmDelete = false
    var onDeleted: () -> Void = {}
    @Environment(Library.self) private var library
    @Environment(Player.self) private var player

    var body: some View {
        if let p = library.playlists.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(p.name).font(.title.bold())
                        Text("\(p.tracks.count) kappaletta").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Poista soittolista", systemImage: "trash") }
                        .help("Poista soittolista")
                    if !p.tracks.isEmpty {
                        Button { player.play(p.tracks) } label: { Label("Soita", systemImage: "play.fill") }
                            .buttonStyle(.borderedProminent)
                    }
                }.padding()
                if p.tracks.isEmpty {
                    ContentUnavailableView("Tyhjä soittolista", systemImage: "music.note.list", description: Text("Lisää kappaleita hausta hiiren oikealla painikkeella."))
                } else {
                    TrackList(tracks: p.tracks, onDelete: { library.remove(at: $0, from: id) }, playlistID: id)
                }
            }
            .confirmationDialog("Poistetaanko soittolista \"\(p.name)\"?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Poista", role: .destructive) { library.delete(id); onDeleted() }
                Button("Peruuta", role: .cancel) {}
            } message: { Text("Kappaleet säilyvät suosikeissa ja kirjastossa. Toimintoa ei voi perua.") }
        } else {
            ContentUnavailableView("Soittolistaa ei löydy", systemImage: "questionmark.folder")
        }
    }
}

// MARK: - Kappalelista

struct TrackList: View {
    let tracks: [Track]
    var onDelete: ((IndexSet) -> Void)? = nil
    var playlistID: UUID? = nil

    var body: some View {
        List {
            ForEach(Array(tracks.enumerated()), id: \.offset) { i, _ in
                TrackRowView(tracks: tracks, index: i, playlistID: playlistID)
            }
            .onDelete(perform: onDelete)
        }
    }
}

struct TrackRowView: View {
    let tracks: [Track]
    let index: Int
    var playlistID: UUID? = nil
    @Environment(Player.self) private var player
    @Environment(Library.self) private var library

    var body: some View {
        // Lista voi päivittyä (esim. uusi haku) kesken piirron: vanhaa indeksiä ei saa lukea uudesta listasta
        if index < tracks.count { row(tracks[index]) }
    }

    @ViewBuilder private func row(_ t: Track) -> some View {
        HStack(spacing: 12) {
            Button { player.play(tracks, start: index) } label: {
                if player.current?.id == t.id {
                    Image(systemName: player.isPlaying ? "speaker.wave.2.fill" : "speaker.fill").foregroundStyle(.tint)
                } else {
                    Text("\(index + 1)").foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 28)

            if t.source != nil, let u = t.thumbnailURL {
                AsyncImage(url: u) { $0.resizable().scaledToFill() } placeholder: { Rectangle().fill(.quaternary) }
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(t.title).lineLimit(1)
                let sub = [t.artist, t.source != nil ? t.sourceLabel : nil].compactMap { $0 }.joined(separator: " · ")
                if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer()
            Button { library.toggleFavorite(t) } label: {
                Image(systemName: library.isFavorite(t) ? "heart.fill" : "heart")
                    .foregroundStyle(library.isFavorite(t) ? Color.pink : .secondary)
            }
            .buttonStyle(.plain)
            .help(library.isFavorite(t) ? "Poista suosikeista" : "Lisää suosikkeihin")
            if t.isLive { Text("LIVE").font(.caption.bold()).foregroundStyle(.red) }
            else if let d = t.duration { Text(formatTime(d)).monospacedDigit().foregroundStyle(.secondary) }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { player.play(tracks, start: index) }
        .contextMenu {
            TrackMenu(track: t) { player.play(tracks, start: index) }
            if let id = playlistID {
                Divider()
                Button("Poista tältä soittolistalta", role: .destructive) { library.remove(at: IndexSet(integer: index), from: id) }
            }
        }
    }
}

/// Kappaleen oikean painikkeen valikko
struct TrackMenu: View {
    let track: Track
    let play: () -> Void
    @Environment(Library.self) private var library

    var body: some View {
        Button("Soita", systemImage: "play", action: play)
        Divider()
        Button(library.isLiked(track) ? "Poista tykkäys" : "Tykkää",
               systemImage: library.isLiked(track) ? "hand.thumbsup.fill" : "hand.thumbsup") { library.toggleLike(track) }
        Button(library.isFavorite(track) ? "Poista suosikeista" : "Lisää suosikkeihin",
               systemImage: library.isFavorite(track) ? "heart.fill" : "heart") { library.toggleFavorite(track) }
        Menu("Lisää soittolistalle", systemImage: "text.badge.plus") {
            if library.userPlaylists.isEmpty { Text("Ei vielä soittolistoja") }
            ForEach(library.userPlaylists) { p in
                Button(p.name) { library.add([track], to: p.id) }
            }
        }
        Button("Luo uusi soittolista…", systemImage: "plus") { library.newPlaylistTracks = [track] }
    }
}

struct AddToPlaylistMenu: View {
    let tracks: [Track]
    let title: String
    @Environment(Library.self) private var library

    var body: some View {
        Menu(title) {
            ForEach(library.userPlaylists) { p in
                Button(p.name) { library.add(tracks, to: p.id) }
            }
            if !library.userPlaylists.isEmpty { Divider() }
            Button("Uusi soittolista…") { library.newPlaylistTracks = tracks }
        }
    }
}

// MARK: - Soitinpalkki

@MainActor
func volumeIcon(_ p: Player) -> String {
    if p.isMuted || p.volume == 0 { return "speaker.slash.fill" }
    if p.volume < 0.34 { return "speaker.wave.1.fill" }
    if p.volume < 0.67 { return "speaker.wave.2.fill" }
    return "speaker.wave.3.fill"
}

struct PlayerBar: View {
    @Environment(Player.self) private var player
    @State private var scrub: Double?
    var onShowNowPlaying: () -> Void = {}

    var body: some View {
        @Bindable var player = player
        let live = player.current?.isLive == true
        HStack(spacing: 18) {
            Button(action: onShowNowPlaying) {
                HStack(spacing: 10) {
                    if let t = player.current {
                        AsyncImage(url: t.thumbnailURL) { $0.resizable().scaledToFill() } placeholder: { Rectangle().fill(.quaternary) }
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.current?.title ?? "Ei soitettavaa").font(.headline).lineLimit(1)
                        Text(live && player.liveSong != nil ? "♪ " + (player.liveSong ?? "") : [player.current?.artist, player.current?.albumTitle].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Näytä mikä soi")
            .frame(width: 280, alignment: .leading)
            .contextMenu {
                if let t = player.current { TrackMenu(track: t) { if !player.isPlaying { player.togglePlay() } } }
            }

            HStack(spacing: 14) {
                Button { player.previous() } label: { Image(systemName: "backward.fill") }
                Button { player.togglePlay() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 34))
                }
                .keyboardShortcut(.space, modifiers: [])
                Button { player.next() } label: { Image(systemName: "forward.fill") }
            }
            .buttonStyle(.plain)
            .disabled(player.current == nil)

            HStack(spacing: 8) {
                Text(live ? "LIVE" : formatTime(scrub ?? player.currentTime)).monospacedDigit().font(.caption)
                Slider(value: Binding(get: { scrub ?? player.currentTime }, set: { scrub = $0 }),
                       in: 0...max(player.duration, 1),
                       onEditingChanged: { editing in
                           if !editing, let s = scrub { player.seek(to: s); scrub = nil }
                       })
                    .disabled(live)
                Text(live ? "" : formatTime(player.duration)).monospacedDigit().font(.caption)
            }

            Toggle(isOn: $player.shuffle) { Image(systemName: "shuffle") }
                .toggleStyle(.button).buttonStyle(.plain)
                .foregroundStyle(player.shuffle ? Color.accentColor : .secondary)
                .help("Satunnaistoisto")
            Button { player.isMuted.toggle() } label: {
                Image(systemName: volumeIcon(player)).frame(width: 22).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(player.isMuted ? "Poista mykistys" : "Mykistä")
            Slider(value: $player.volume, in: 0...1).frame(width: 110)
                .help("Äänenvoimakkuus (⌘↑ / ⌘↓)")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }
}

// MARK: - Nettiradio

struct RadioView: View {
    @State private var model = RadioModel()
    @Environment(Library.self) private var library

    var body: some View {
        NavigationStack {
            List {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(RadioModel.genres, id: \.0) { g in
                            Button(g.0) { model.query = g.1; Task { await model.run(reset: true) } }
                                .buttonStyle(.bordered)
                        }
                    }
                }
                .listRowSeparator(.hidden)

                Picker("Maa", selection: $model.country) {
                    Text("Kaikki maat").tag("")
                    ForEach(RadioModel.countries, id: \.0) { Text($0.1).tag($0.0) }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: 320, alignment: .leading)
                .onChange(of: model.country) { _, _ in Task { await model.run(reset: true) } }

                let mine = library.favorites.filter { $0.isLive }
                if !mine.isEmpty && model.query.isEmpty {
                    Section("Omat asemat") {
                        ForEach(Array(mine.enumerated()), id: \.offset) { i, _ in TrackRowView(tracks: mine, index: i) }
                    }
                }
                if let e = model.error { Text(e).font(.caption).foregroundStyle(.orange) }
                let found = model.tracks
                if !found.isEmpty {
                    Section(model.query.isEmpty ? "Suosituimmat asemat" : "Haku: \(model.query)") {
                        ForEach(Array(found.enumerated()), id: \.offset) { i, _ in
                            TrackRowView(tracks: found, index: i)
                        }
                    }
                }
                if model.loading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if model.canMore {
                    Button("Näytä lisää") { Task { await model.run(reset: false) } }.frame(maxWidth: .infinity)
                } else if model.hasSearched && model.tracks.isEmpty && model.error == nil {
                    Text("Ei asemia.").foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Nettiradio")
            .searchable(text: $model.query, prompt: "Aseman nimi tai tyyli")
            .onSubmit(of: .search) { Task { await model.run(reset: true) } }
            .task { if !model.hasSearched { await model.run(reset: true) } }
        }
    }
}
