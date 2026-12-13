import Foundation
import Observation
import SwiftUI

/// Haun tila ja logiikka iOS/tvOS-näkymille (macOS-versiolla on oma vastaava SearchView-tilansa).
@Observable @MainActor
final class SearchModel {
    var query = ""
    /// Valittu tyyli (hakusana, esim. "finnish"); hakusana etsitään sen sisältä. Tyhjä = ei rajausta.
    var genre = ""
    var source: MusicSource = AppSettings.defaultSource
    var items: [ArchiveItem] = []
    var tracks: [Track] = []
    var page = 1
    var loading = false
    var canMore = false
    var notes: [String] = []
    var hasSearched = false
    @ObservationIgnored private var requestID = 0

    static let genres: [(String, String)] = [
        ("Blues", "blues"), ("Jazz", "jazz"), ("Klassinen", "classical"), ("Rock", "rock"), ("Folk", "folk"),
        ("Elektroninen", "electronic"), ("Hip hop", "hip hop"), ("Ambient", "ambient"), ("Suomi", "finnish"), ("Podcast", "podcast"),
    ]

    static func genreName(_ term: String) -> String { genres.first { $0.1 == term }?.0 ?? term }

    /// Tyylipainike: valitse tyyli (uusi napautus poistaa rajauksen). Mahdollinen hakusana säilyy.
    func toggleGenre(_ g: String) async {
        genre = (genre == g) ? "" : g
        await run(reset: true)
    }

    func run(reset: Bool) async {
        requestID += 1
        let myID = requestID
        if reset { page = 1; items = []; tracks = []; notes = [] } else { page += 1 }
        loading = true
        hasSearched = true
        let targets: [MusicSource] = source == .all ? MusicSource.combined : [source]
        let q = query
        let g = genre
        let p = page

        var results: [(MusicSource, Batch?, String?)] = []
        await withTaskGroup(of: (MusicSource, Batch?, String?).self) { group in
            for s in targets {
                group.addTask {
                    do { return (s, try await SourcesAPI.fetch(s, query: q, genre: g, page: p), nil) }
                    catch {
                        if error is CancellationError || (error as? URLError)?.code == .cancelled { return (s, nil, nil) }
                        return (s, nil, "\(s.shortTitle): \(error.localizedDescription)")
                    }
                }
            }
            for await r in group { results.append(r) }
        }
        guard myID == requestID else { return }
        loading = false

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

/// Hakutulosten järjestys: täsmäosumat (artisti, nimi) ensin, muuten lähteiden oma järjestys säilyy.
enum SearchRanking {
    private static func tokens(_ q: String) -> [String] {
        q.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count > 1 }
    }

    /// 4 = artisti täsmää, 3 = nimi täsmää, 2 = kaikki sanat nimessä tai artistissa yhdessä, 1 = osa sanoista, 0 = ei osumaa
    static func score(title: String, creator: String?, tokens t: [String], phrase: String) -> Int {
        let ti = title.lowercased(), cr = (creator ?? "").lowercased()
        if cr == phrase || cr.hasPrefix(phrase) { return 4 }
        if ti == phrase || ti.hasPrefix(phrase) { return 3 }
        let both = ti + " " + cr
        if t.isEmpty { return 0 }
        if t.allSatisfy({ both.contains($0) }) { return 2 }
        return t.contains(where: { both.contains($0) }) ? 1 : 0
    }

    static func rank(_ items: [ArchiveItem], query: String) -> [ArchiveItem] {
        let phrase = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !phrase.isEmpty else { return items }
        let t = tokens(phrase)
        let scored = items.enumerated().map { (i, it) in (i, it, score(title: it.title, creator: it.creator, tokens: t, phrase: phrase)) }
        return scored.sorted { $0.2 != $1.2 ? $0.2 > $1.2 : $0.0 < $1.0 }.map { $0.1 }
    }

    /// Kappaleet: täsmäosumat ensin, loput säilyttävät lähteiden vuorottelujärjestyksen.
    static func rank(_ tracks: [Track], query: String) -> [Track] {
        let phrase = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !phrase.isEmpty else { return tracks }
        let t = tokens(phrase)
        let scored = tracks.enumerated().map { (i, tr) in (i, tr, score(title: tr.title, creator: tr.artist, tokens: t, phrase: phrase)) }
        return scored.sorted { $0.2 != $1.2 ? $0.2 > $1.2 : $0.0 < $1.0 }.map { $0.1 }
    }
}

/// Nettiradiovälilehden tila: asemat maittain, tyylin tai nimen mukaan (Radio Browser).
@Observable @MainActor
final class RadioModel {
    var query = ""
    var country: String { didSet { UserDefaults.standard.set(country, forKey: AppSettings.radioCountryKey) } }
    var tracks: [Track] = []
    var loading = false
    var canMore = false
    var hasSearched = false
    var error: String?
    private var page = 1
    @ObservationIgnored private var requestID = 0

    static let countries: [(String, String)] = [
        ("FI", "Suomi"), ("SE", "Ruotsi"), ("NO", "Norja"), ("DK", "Tanska"), ("EE", "Viro"), ("DE", "Saksa"), ("GB", "Britannia"),
        ("US", "USA"), ("FR", "Ranska"), ("IT", "Italia"), ("ES", "Espanja"), ("NL", "Alankomaat"), ("JP", "Japani"), ("BR", "Brasilia"),
    ]
    /// (näkyvä nimi, hakusana)
    static let genres: [(String, String)] = [
        ("Suosituimmat", ""), ("Pop", "pop"), ("Rock", "rock"), ("Jazz", "jazz"), ("Blues", "blues"), ("Klassinen", "classical"),
        ("Uutiset", "news"), ("Puhe", "talk"), ("Elektroninen", "electronic"), ("Kantri", "country"), ("Hip hop", "hip hop"),
        ("Folk", "folk"), ("Ambient", "ambient"), ("Oldies", "oldies"),
    ]

    init() {
        AppSettings.registerDefaults()
        country = UserDefaults.standard.string(forKey: AppSettings.radioCountryKey) ?? "FI"
    }

    func run(reset: Bool) async {
        requestID += 1
        let myID = requestID
        if reset { page = 1; tracks = []; error = nil } else { page += 1 }
        loading = true
        hasSearched = true
        let q = query, p = page
        do {
            let batch = try await SourcesAPI.fetch(.radio, query: q, page: p)
            guard myID == requestID else { return }
            var known = Set(tracks.map { $0.id })
            tracks += batch.tracks.filter { known.insert($0.id).inserted }
            if reset { tracks = SearchRanking.rank(tracks, query: q) }
            canMore = batch.full
        } catch {
            guard myID == requestID else { return }
            if !(error is CancellationError || (error as? URLError)?.code == .cancelled) {
                self.error = "Radioasemien haku epäonnistui: \(error.localizedDescription)"
            }
        }
        if myID == requestID { loading = false }
    }
}
