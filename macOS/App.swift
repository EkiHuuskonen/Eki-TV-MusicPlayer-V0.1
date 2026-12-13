import SwiftUI

@main
struct ArkistoSoitinApp: App {
    @State private var player = Player()
    @State private var library = Library()

    init() {
        // Testitila: ArkistoSoitin --sources hakusana  (tulostaa jokaisen lähteen tulokset)
        if let i = CommandLine.arguments.firstIndex(of: "--sources"), i + 1 < CommandLine.arguments.count {
            let q = CommandLine.arguments[i + 1]
            Task {
                for s in MusicSource.allCases where s != .all {
                    do {
                        let b = try await SourcesAPI.fetch(s, query: q, page: 1)
                        print("\(s.title): \(b.items.count) julkaisua, \(b.tracks.count) kappaletta, lisää=\(b.full)")
                        if let t = b.tracks.first { print("   esim.", t.title, "|", t.artist ?? "-", "|", t.url.absoluteString.prefix(90)) }
                        if let it = b.items.first { print("   esim.", it.title) }
                    } catch { print("\(s.title): VIRHE \(error.localizedDescription)") }
                }
                exit(0)
            }
        }
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(player)
                .environment(library)
                .frame(minWidth: 900, minHeight: 600)
        }
        .commands {
            CommandMenu("Soitin") {
                Button("Äänenvoimakkuus +") { player.changeVolume(by: 0.1) }.keyboardShortcut(.upArrow, modifiers: .command)
                Button("Äänenvoimakkuus −") { player.changeVolume(by: -0.1) }.keyboardShortcut(.downArrow, modifiers: .command)
                Button("Mykistä") { player.isMuted.toggle() }.keyboardShortcut("m", modifiers: [.command, .shift])
                Divider()
                Button("Seuraava kappale") { player.next() }.keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Edellinen kappale") { player.previous() }.keyboardShortcut(.leftArrow, modifiers: .command)
            }
        }

        Settings {
            SettingsView().environment(library)
        }
    }
}
