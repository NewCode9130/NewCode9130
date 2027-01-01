import CoreLocation
import Observation

@MainActor @Observable
final class FollowModel {
    private(set) var follower: RouteFollower
    private(set) var guidance: RouteFollower.Guidance?
    private(set) var hasArrived = false

    @ObservationIgnored private let location: LocationService
    private var position: Coordinate?
    private var course: Double?

    init(path: [Coordinate], location: LocationService) {
        follower = RouteFollower(path: path)
        self.location = location
    }

    func start() {
        if location.authorization == .notDetermined { location.requestPermission() }
        location.start(.following) { [weak self] in self?.receive($0) }
    }

    func stop() { location.stop(.following) }

    /// Di quanto girarsi, in gradi, per avere davanti il prossimo tratto.
    /// Usa la bussola, oppure la direzione di marcia se la bussola non c'è.
    var turn: Double? {
        guard let position, let guidance, let facing = location.heading ?? course else { return nil }
        return Geo.bearing(from: position, to: guidance.target) - facing
    }

    private func receive(_ location: CLLocation) {
        guard !hasArrived,
              location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 100,
              location.timestamp.timeIntervalSinceNow > -15 else { return }
        let position = Coordinate(location.coordinate)
        self.position = position
        course = location.course >= 0 && location.speed > 0.5 ? location.course : nil
        guidance = follower.update(position: position, accuracy: location.horizontalAccuracy)
        hasArrived = guidance?.hasArrived ?? false
    }
}
