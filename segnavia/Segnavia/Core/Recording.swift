import Foundation

/// Un tratto registrato senza interruzioni. Ogni pausa ne apre uno nuovo.
struct TrackSegment: Codable, Hashable {
    var start: Date
    var end: Date?
    var points: [TrackPoint] = []
}

/// Un percorso in corso di registrazione.
struct Recording {
    /// Oltre questa incertezza (in metri) un punto farebbe più danno che altro.
    static let worstUsableAccuracy = 50.0
    /// Oltre questa velocità (in m/s) è un salto del GPS, non uno spostamento.
    static let fastestPlausibleSpeed = 90.0

    private(set) var segments: [TrackSegment] = []
    private(set) var distance = 0.0

    var isActive: Bool { segments.last.map { $0.end == nil } ?? false }
    var pointCount: Int { segments.reduce(0) { $0 + $1.points.count } }
    var startDate: Date? { segments.first?.start }

    func duration(at now: Date) -> TimeInterval {
        segments.reduce(0) { $0 + max(0, ($1.end ?? now).timeIntervalSince($1.start)) }
    }

    mutating func start(at date: Date) {
        guard !isActive else { return }
        segments.append(TrackSegment(start: date))
    }

    mutating func pause(at date: Date) {
        guard isActive else { return }
        let index = segments.count - 1
        segments[index].end = max(date, segments[index].start)
    }

    /// Dice se il punto è affidabile e abbastanza lontano dal precedente da meritare di essere tenuto.
    /// Senza questo filtro, stando fermi il GPS "balla" e aggiunge metri mai percorsi.
    func accepts(_ point: TrackPoint) -> Bool {
        guard isActive, let segment = segments.last else { return false }
        guard point.accuracy >= 0, point.accuracy <= Self.worstUsableAccuracy else { return false }
        // Appena acceso, il GPS può riproporre una vecchia posizione in memoria.
        guard point.time >= segment.start.addingTimeInterval(-2) else { return false }
        guard let last = segment.points.last else { return true }

        let elapsed = point.time.timeIntervalSince(last.time)
        guard elapsed > 0 else { return false }
        let moved = Geo.distance(last.coordinate, point.coordinate)
        guard moved >= max(5, min(point.accuracy, 20) / 2) else { return false }
        return moved / elapsed <= Self.fastestPlausibleSpeed
    }

    /// Aggiunge il punto così com'è: il filtro si applica prima, con `accepts`.
    mutating func append(_ point: TrackPoint) {
        guard isActive else { return }
        let index = segments.count - 1
        if let last = segments[index].points.last {
            distance += Geo.distance(last.coordinate, point.coordinate)
        }
        segments[index].points.append(point)
    }
}
