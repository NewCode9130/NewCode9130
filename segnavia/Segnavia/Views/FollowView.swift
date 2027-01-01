import MapKit
import SwiftUI

/// La guida lungo un percorso salvato: freccia in alto, mappa che ruota con te.
struct FollowView: View {
    let title: String
    let path: [Coordinate]

    @Environment(LocationService.self) private var location
    @State private var model: FollowModel?

    var body: some View {
        ZStack {
            if let model { FollowContent(title: title, model: model) }
        }
        .onAppear {
            guard model == nil else { return }
            let model = FollowModel(path: path, location: location)
            self.model = model
            model.start()
            // Lo schermo resta acceso: la freccia serve mentre si cammina.
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            model?.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}

private struct FollowContent: View {
    let title: String
    let model: FollowModel

    @Environment(LocationService.self) private var location
    @Environment(\.dismiss) private var dismiss
    @State private var camera = MapCameraPosition.userLocation(followsHeading: true, fallback: .automatic)

    private enum Status { case noPermission, searching, onRoute, offRoute, arrived }

    private var status: Status {
        if model.hasArrived { return .arrived }
        if !location.isAuthorized && location.authorization != .notDetermined { return .noPermission }
        guard let guidance = model.guidance else { return .searching }
        return guidance.isOnRoute ? .onRoute : .offRoute
    }

    var body: some View {
        let line = model.follower.split()
        Map(position: $camera) {
            TrailLine(path: line.done, color: .gray)
            TrailLine(path: line.ahead)
            EndMarker(path: model.follower.path)
            UserAnnotation()
        }
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .safeAreaInset(edge: .top, spacing: 0) { instruction }
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .sensoryFeedback(trigger: status) { _, new in
            switch new {
            case .offRoute: .warning
            case .arrived: .success
            default: nil
            }
        }
    }

    private var instruction: some View {
        HStack(spacing: 16) {
            symbol.frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline).font(.title2.weight(.semibold))
                Text(detail).font(.subheadline)
                if status == .noPermission { SettingsButton(title: "Apri Impostazioni") }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .foregroundStyle(status == .offRoute ? AnyShapeStyle(.black) : AnyShapeStyle(.primary))
        .background(status == .offRoute ? AnyShapeStyle(Color.yellow) : AnyShapeStyle(.regularMaterial))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var symbol: some View {
        switch status {
        case .arrived:
            Image(systemName: "flag.checkered").font(.system(size: 40, weight: .semibold))
        case .noPermission:
            Image(systemName: "location.slash").font(.system(size: 40, weight: .semibold))
        case .searching:
            ProgressView().controlSize(.large)
        case .onRoute, .offRoute:
            if let turn = model.turn {
                TurnArrow(turn: turn)
            } else {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.system(size: 36, weight: .semibold))
            }
        }
    }

    private var headline: String {
        switch status {
        case .arrived: "Sei arrivato"
        case .noPermission: "Posizione non consentita"
        case .searching: "Cerco la tua posizione"
        case .onRoute: "Sei sul percorso"
        case .offRoute: "Sei fuori percorso"
        }
    }

    private var detail: String {
        switch status {
        case .arrived: return "Il percorso finisce qui."
        case .noPermission: return "Senza la posizione non posso guidarti."
        case .searching: return "All'aperto ci vuole meno."
        case .onRoute:
            return model.turn == nil ? "Segui la linea rossa sulla mappa." : "Vai nella direzione della freccia."
        case .offRoute:
            let distance = Format.roughDistance(model.guidance?.distanceFromRoute ?? 0)
            return "La linea rossa è a \(distance)."
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            Stat(title: title, value: Format.roughDistance(model.hasArrived
                ? 0 : model.guidance?.remaining ?? model.follower.length))
            Button(model.hasArrived ? "Chiudi" : "Termina") { dismiss() }
                .buttonStyle(BigButtonStyle(isProminent: model.hasArrived))
                .frame(maxWidth: 160)
        }
        .padding()
        .background(.regularMaterial)
    }
}

private struct EndMarker: MapContent {
    let path: [Coordinate]

    var body: some MapContent {
        if let last = path.last {
            Marker("Arrivo", systemImage: "flag.checkered", coordinate: last.location).tint(Color.segnavia)
        }
    }
}

/// Freccia che gira sempre per la via più breve: da 350° a 10° fa 20 gradi, non 340.
private struct TurnArrow: View {
    let turn: Double
    @State private var angle: Double?

    var body: some View {
        Image(systemName: "arrow.up")
            .font(.system(size: 48, weight: .heavy))
            .rotationEffect(.degrees(angle ?? turn))
            .onAppear { angle = turn }
            .onChange(of: turn) { _, new in
                let current = angle ?? new
                let delta = (new - current).remainder(dividingBy: 360)
                withAnimation(.easeOut(duration: 0.25)) { angle = current + delta }
            }
            .accessibilityLabel(spokenDirection)
    }

    private var spokenDirection: String {
        switch turn.remainder(dividingBy: 360) {
        case -30...30: "Vai dritto"
        case 30...150: "Gira a destra"
        case -150 ... -30: "Gira a sinistra"
        default: "Torna indietro"
        }
    }
}
