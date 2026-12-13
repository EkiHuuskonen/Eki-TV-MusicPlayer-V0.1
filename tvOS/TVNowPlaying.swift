import SwiftUI

/// "Nyt soi" Apple TV:lle: iso kansikuva ja ohjaimet.
struct TVNowPlayingTab: View {
    @Environment(Player.self) private var player
    @Environment(Library.self) private var library

    var body: some View {
        if let t = player.current {
            HStack(alignment: .top, spacing: 80) {
                VStack(spacing: 28) {
                    Cover(url: t.thumbnailURL, size: 520, radius: 24)
                        .shadow(radius: 20, y: 10)
                    VStack(spacing: 6) {
                        Text(t.title).font(.title2.bold()).lineLimit(2).multilineTextAlignment(.center)
                        if let a = t.artist { Text(a).foregroundStyle(.secondary).lineLimit(1) }
                        if t.isLive, let s = player.liveSong { Label(s, systemImage: "music.note").font(.title3).foregroundStyle(.tint).lineLimit(2) }
                    }
                    ProgressView(value: min(player.currentTime, max(player.duration, 1)), total: max(player.duration, 1))
                        .frame(width: 520)
                    HStack(spacing: 30) {
                        Button { player.previous() } label: { Image(systemName: "backward.fill") }
                        Button { player.togglePlay() } label: { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill") }
                        Button { player.next() } label: { Image(systemName: "forward.fill") }
                        Button { library.toggleFavorite(t) } label: {
                            Image(systemName: library.isFavorite(t) ? "heart.fill" : "heart")
                        }
                    }
                    .buttonStyle(.bordered)
                    .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(60)
        } else {
            ContentUnavailableView("Ei soitettavaa", systemImage: "waveform", description: Text("Valitse kappale hausta tai kirjastosta."))
        }
    }
}
