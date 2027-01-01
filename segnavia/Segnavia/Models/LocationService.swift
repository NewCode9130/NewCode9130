import CoreLocation
import Observation

/// Unico punto di contatto con il GPS. Chi ne ha bisogno si iscrive, e quando nessuno lo usa è spento.
@MainActor @Observable
final class LocationService: NSObject {
    enum Use { case recording, following }

    private(set) var authorization: CLAuthorizationStatus
    private(set) var isPrecise: Bool
    /// Dove punta il telefono, in gradi dal nord.
    private(set) var heading: Double?

    @ObservationIgnored var onAuthorizationChange: (() -> Void)?
    @ObservationIgnored private var listeners: [Use: (CLLocation) -> Void] = [:]
    @ObservationIgnored private let manager = CLLocationManager()

    var isAuthorized: Bool { authorization == .authorizedWhenInUse || authorization == .authorizedAlways }

    override init() {
        authorization = manager.authorizationStatus
        isPrecise = manager.accuracyAuthorization == .fullAccuracy
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
        // Se fosse iOS a decidere le pause, dopo una sosta la registrazione non ripartirebbe.
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
    }

    func requestPermission() { manager.requestWhenInUseAuthorization() }

    func start(_ use: Use, listener: @escaping (CLLocation) -> Void) {
        listeners[use] = listener
        refresh()
    }

    func stop(_ use: Use) {
        listeners[use] = nil
        refresh()
    }

    private func refresh() {
        // Solo la registrazione continua a schermo bloccato.
        manager.allowsBackgroundLocationUpdates = listeners[.recording] != nil
        if listeners.isEmpty { manager.stopUpdatingLocation() } else { manager.startUpdatingLocation() }
        if listeners[.following] != nil {
            manager.startUpdatingHeading()
        } else {
            manager.stopUpdatingHeading()
            heading = nil
        }
    }
}

// CoreLocation chiama il delegato sul thread in cui è nato il manager: quello principale.
extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            for location in locations {
                for listener in listeners.values { listener(location) }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        MainActor.assumeIsolated {
            guard newHeading.headingAccuracy >= 0 else { heading = nil; return }
            heading = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            authorization = self.manager.authorizationStatus
            isPrecise = self.manager.accuracyAuthorization == .fullAccuracy
            onAuthorizationChange?()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Errori passeggeri (per esempio in galleria): CoreLocation continua a provare da solo.
    }
}
