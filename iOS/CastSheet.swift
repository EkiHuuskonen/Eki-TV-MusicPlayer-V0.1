import SwiftUI
import AVKit

/// Järjestelmän AirPlay- ja Bluetooth-valitsin (kuulokkeet, auto, AirPlay-kaiuttimet, Apple TV, HomePod).
struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.tintColor = .secondaryLabel
        v.activeTintColor = .systemRed
        v.prioritizesVideoDevices = false
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

/// "Soita laitteella" -rivi Nyt soi -näkymässä.
struct CastButtons: View {
    var body: some View {
        VStack(spacing: 2) {
            RoutePicker().frame(width: 38, height: 38)
            Text("AirPlay / Bluetooth").font(.caption2).foregroundStyle(.secondary)
        }
    }
}
