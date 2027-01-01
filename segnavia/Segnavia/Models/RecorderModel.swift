import CoreLocation
import Observation

@MainActor @Observable
final class RecorderModel {
    enum Phase { case idle, recording, paused }

    private(set) var recording: Recording?
    /// Vero se la registrazione è stata ritrovata dopo una chiusura imprevista.
    private(set) var wasRecovered = false
    private(set) var hasWeakSignal = false
    /// Vero se il diario su disco non si riesce a scrivere (di solito: memoria piena).
    private(set) var isUnprotected = false
    var needsPermission = false

    @ObservationIgnored private var isWaitingForPermission = false
    @ObservationIgnored private let location: LocationService
    @ObservationIgnored private let journal: RecordingJournal

    var phase: Phase {
        guard let recording else { return .idle }
        return recording.isActive ? .recording : .paused
    }

    init(location: LocationService, journal: RecordingJournal) {
        self.location = location
        self.journal = journal
        recording = journal.recover()
        wasRecovered = recording != nil
        location.onAuthorizationChange = { [weak self] in self?.permissionChanged() }
    }

    /// Comincia una nuova registrazione oppure riprende quella in pausa.
    func start() {
        switch location.authorization {
        case .notDetermined:
            isWaitingForPermission = true
            location.requestPermission()
        case .authorizedAlways, .authorizedWhenInUse:
            begin()
        default:
            needsPermission = true
        }
    }

    func pause() {
        guard phase == .recording else { return }
        let now = Date.now
        recording?.pause(at: now)
        write(.pause(now))
        location.stop(.recording)
        hasWeakSignal = false
    }

    func save(as name: String, in store: RouteStore) throws -> RouteSummary? {
        guard let recording else { return nil }
        let route = try store.save(recording, name: name)
        discard()
        return route
    }

    func discard() {
        location.stop(.recording)
        recording = nil
        journal.clear()
        wasRecovered = false
        hasWeakSignal = false
        isUnprotected = false
    }

    private func permissionChanged() {
        guard isWaitingForPermission, location.authorization != .notDetermined else { return }
        isWaitingForPermission = false
        start()
    }

    private func begin() {
        guard phase != .recording else { return }
        let now = Date.now
        var recording = self.recording ?? Recording()
        recording.start(at: now)
        self.recording = recording
        wasRecovered = false
        write(.start(now))
        location.start(.recording) { [weak self] in self?.receive($0) }
    }

    private func receive(_ location: CLLocation) {
        hasWeakSignal = location.horizontalAccuracy < 0
            || location.horizontalAccuracy > Recording.worstUsableAccuracy
        let point = TrackPoint(
            coordinate: Coordinate(location.coordinate),
            altitude: location.verticalAccuracy > 0 ? location.altitude : nil,
            accuracy: location.horizontalAccuracy,
            time: location.timestamp)
        guard recording?.accepts(point) == true else { return }
        recording?.append(point)
        write(.point(point))
    }

    private func write(_ event: RecordingJournal.Event) {
        do { try journal.append(event) } catch { isUnprotected = true }
    }
}

extension Coordinate {
    init(_ coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    var location: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
