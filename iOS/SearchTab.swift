import SwiftUI

struct SearchTab: View {
    @State private var model = SearchModel()

    var body: some View {
        NavigationStack {
            List {
                LogoHeader()
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(SearchModel.genres, id: \.0) { g in
                            Button(g.0) { Task { await model.toggleGenre(g.1) } }
                                .buttonStyle(.bordered).controlSize(.small)
                                .tint(model.genre == g.1 ? Color.accentColor : Color.secondary)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)

                Picker("Lähde", selection: $model.source) {
                    ForEach(MusicSource.searchable) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .onChange(of: model.source) { _, _ in Task { await model.run(reset: true) } }

                ForEach(model.notes, id: \.self) { Text($0).font(.caption).foregroundStyle(.orange) }

                if !model.items.isEmpty {
                    Section(model.query.isEmpty ? "Albumit" : "Albumit – artistin omat ensin") {
                        ForEach(model.items) { item in
                            NavigationLink(value: item) { AlbumRow(item: item) }
                        }
                    }
                }
                if !model.tracks.isEmpty {
                    Section(model.source == .radio ? "Nettiradiot" : "Yksittäiset kappaleet") {
                        TrackListSection(tracks: model.tracks)
                    }
                }

                if model.loading {
                    ProgressView().frame(maxWidth: .infinity).listRowSeparator(.hidden)
                } else if model.canMore {
                    Button("Näytä lisää") { Task { await model.run(reset: false) } }
                        .frame(maxWidth: .infinity).listRowSeparator(.hidden)
                } else if model.hasSearched && model.items.isEmpty && model.tracks.isEmpty && model.notes.isEmpty {
                    Text("Ei tuloksia.").foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .listStyle(.plain)
            .navigationTitle(model.genre.isEmpty ? (model.query.isEmpty ? "Suosituimmat" : "Haku") : SearchModel.genreName(model.genre))
            .navigationDestination(for: ArchiveItem.self) { AlbumDetailView(item: $0) }
            .searchable(text: $model.query, prompt: model.genre.isEmpty ? "Artisti, kappale tai aihe" : "Hae tyylistä: \(SearchModel.genreName(model.genre))")
            .onSubmit(of: .search) { Task { await model.run(reset: true) } }
            .task { if !model.hasSearched { await model.run(reset: true) } }
        }
    }
}

struct RadioTab: View {
    @State private var model = RadioModel()
    @Environment(Library.self) private var library

    var body: some View {
        NavigationStack {
            List {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(RadioModel.genres, id: \.0) { g in
                            Button(g.0) { model.query = g.1; Task { await model.run(reset: true) } }
                                .buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)

                Picker("Maa", selection: $model.country) {
                    Text("Kaikki maat").tag("")
                    ForEach(RadioModel.countries, id: \.0) { Text($0.1).tag($0.0) }
                }
                .pickerStyle(.menu)
                .onChange(of: model.country) { _, _ in Task { await model.run(reset: true) } }

                let mine = library.favorites.filter { $0.isLive }
                if !mine.isEmpty && model.query.isEmpty {
                    Section("Omat asemat") { TrackListSection(tracks: mine) }
                }
                if let e = model.error { Text(e).font(.caption).foregroundStyle(.orange) }
                if !model.tracks.isEmpty {
                    Section(model.query.isEmpty ? "Suosituimmat asemat" : "Haku: \(model.query)") {
                        TrackListSection(tracks: model.tracks)
                    }
                }
                if model.loading {
                    ProgressView().frame(maxWidth: .infinity).listRowSeparator(.hidden)
                } else if model.canMore {
                    Button("Näytä lisää") { Task { await model.run(reset: false) } }
                        .frame(maxWidth: .infinity).listRowSeparator(.hidden)
                } else if model.hasSearched && model.tracks.isEmpty && model.error == nil {
                    Text("Ei asemia.").foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .listStyle(.plain)
            .navigationTitle("Nettiradio")
            .searchable(text: $model.query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Hae nettiradioasemia")
            .onSubmit(of: .search) { Task { await model.run(reset: true) } }
            .task { if !model.hasSearched { await model.run(reset: true) } }
        }
    }
}
