import MapKit
import SwiftUI

extension Color {
    /// Il rosso dei segnavia dipinti sui sentieri.
    static let segnavia = Color("Segnavia")
}

enum Format {
    static func distance(_ meters: Double) -> String {
        if meters < 1000 { return "\(Int(meters.rounded())) m" }
        return (meters / 1000).formatted(.number.precision(.fractionLength(2))) + " km"
    }

    /// Per la guida: cifre tonde, che non cambiano a ogni passo.
    static func roughDistance(_ meters: Double) -> String {
        meters < 1000 ? "\(Int((meters / 10).rounded()) * 10) m" : distance(meters)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds)).formatted(.time(pattern: .hourMinuteSecond))
    }

    static func defaultName(for date: Date) -> String {
        "Percorso del " + date.formatted(.dateTime.day().month(.wide).hour().minute())
    }
}

/// La linea del percorso: rossa, bordata di bianco per staccare da qualunque sfondo.
struct TrailLine: MapContent {
    let path: [Coordinate]
    var color = Color.segnavia

    var body: some MapContent {
        let points = path.map(\.location)
        MapPolyline(coordinates: points)
            .stroke(.white, style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
        MapPolyline(coordinates: points)
            .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
    }
}

struct EndpointMarkers: MapContent {
    let path: [Coordinate]

    var body: some MapContent {
        if let first = path.first {
            Marker("Partenza", systemImage: "figure.walk", coordinate: first.location).tint(.green)
        }
        if path.count > 1, let last = path.last {
            Marker("Arrivo", systemImage: "flag.checkered", coordinate: last.location).tint(Color.segnavia)
        }
    }
}

struct Stat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Text(value).font(.title.weight(.semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct Notice: View {
    let text: String
    let icon: String
    var showsSettings = false

    init(_ text: String, icon: String, showsSettings: Bool = false) {
        self.text = text
        self.icon = icon
        self.showsSettings = showsSettings
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Label(text, systemImage: icon)
            if showsSettings {
                Spacer()
                SettingsButton(title: "Attiva")
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsButton: View {
    let title: String
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button(title) {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
    }
}

/// Pulsanti grandi: si usano camminando, spesso con una mano sola.
struct BigButtonStyle: ButtonStyle {
    var isProminent = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(isProminent ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(isProminent ? AnyShapeStyle(Color.segnavia) : AnyShapeStyle(.fill.secondary),
                        in: .rect(cornerRadius: 14))
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// La sagoma del percorso nell'elenco.
struct RouteShape: Shape {
    let path: [Coordinate]

    func path(in rect: CGRect) -> Path {
        guard let first = path.first, path.count > 1 else { return Path() }
        let scale = cos(first.latitude.radians)
        let xs = path.map { $0.longitude * scale }, ys = path.map { -$0.latitude }
        let minX = xs.min()!, minY = ys.min()!
        let width = xs.max()! - minX, height = ys.max()! - minY
        let size = max(width, height)
        guard size > 0 else { return Path() }
        let factor = min(rect.width, rect.height) / size
        let left = rect.midX - width * factor / 2
        let top = rect.midY - height * factor / 2
        let points = zip(xs, ys).map { x, y -> CGPoint in
            CGPoint(x: left + (x - minX) * factor, y: top + (y - minY) * factor)
        }
        var line = Path()
        line.addLines(points)
        return line
    }
}
