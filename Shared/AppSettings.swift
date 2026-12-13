import Foundation

/// Sovelluksen asetukset (UserDefaults). Käytössä sekä näkymissä (@AppStorage) että soittimessa.
enum AppSettings {
    static let startVolumeModeKey = "startVolumeMode"   // "fixed" = aina sama, "last" = viimeksi käytetty
    static let startVolumeKey = "startVolume"           // 0...1, oletus 0,25
    static let lastVolumeKey = "lastVolume"
    static let defaultSourceKey = "defaultSource"
    static let iCloudSyncKey = "iCloudSync"
    static let radioCountryKey = "radioCountry"         // ISO-maakoodi, tyhjä = kaikki maat

    static let defaultStartVolume = 0.25

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            startVolumeModeKey: "fixed",
            startVolumeKey: defaultStartVolume,
            defaultSourceKey: MusicSource.all.rawValue,
            iCloudSyncKey: true,
            radioCountryKey: "FI",
        ])
    }

    /// Äänenvoimakkuus sovelluksen käynnistyessä
    static var initialVolume: Float {
        registerDefaults()
        let d = UserDefaults.standard
        if d.string(forKey: startVolumeModeKey) == "last", d.object(forKey: lastVolumeKey) != nil {
            return Float(min(1, max(0, d.double(forKey: lastVolumeKey))))
        }
        return Float(min(1, max(0, d.double(forKey: startVolumeKey))))
    }

    static func rememberVolume(_ v: Float) {
        UserDefaults.standard.set(Double(v), forKey: lastVolumeKey)
    }

    static var defaultSource: MusicSource {
        registerDefaults()
        let s = MusicSource(rawValue: UserDefaults.standard.string(forKey: defaultSourceKey) ?? "") ?? .all
        return s == .radio ? .all : s
    }

    static var iCloudSyncEnabled: Bool {
        registerDefaults()
        return UserDefaults.standard.bool(forKey: iCloudSyncKey)
    }
}
