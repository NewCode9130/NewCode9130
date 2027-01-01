import Foundation
import Observation

/// Quello che serve per mostrare un percorso nell'elenco, senza leggerne tutti i punti.
struct RouteSummary: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var date: Date
    var duration: TimeInterval
    var distance: Double
    /// Pochi punti, giusto per disegnare la sagoma nell'elenco.
    var preview: [Coordinate]
}

/// I percorsi salvati sul telefono. Ognuno ha due file: la scheda e i punti.
@MainActor @Observable
final class RouteStore {
    private(set) var routes: [RouteSummary] = []
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
        let files = (try? FileManager.default.contentsOfDirectory(at: directory,
                                                                  includingPropertiesForKeys: nil)) ?? []
        routes = files
            .filter { $0.lastPathComponent.hasSuffix(".scheda.json") }
            .compactMap { try? JSONDecoder().decode(RouteSummary.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date > $1.date }
    }

    func route(_ id: UUID) -> RouteSummary? { routes.first { $0.id == id } }

    func save(_ recording: Recording, name: String) throws -> RouteSummary {
        let segments = recording.segments.filter { !$0.points.isEmpty }
        let summary = RouteSummary(
            name: name,
            date: recording.startDate ?? .now,
            duration: recording.duration(at: .now),
            distance: recording.distance,
            preview: Self.thin(segments.flatMap { $0.points.map(\.coordinate) }, to: 80))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Prima i punti, poi la scheda: nell'elenco non compare mai un percorso vuoto.
        try JSONEncoder().encode(segments).write(to: trackURL(summary.id), options: .atomic)
        try write(summary)
        routes.append(summary)
        routes.sort { $0.date > $1.date }
        return summary
    }

    func segments(of id: UUID) throws -> [TrackSegment] {
        try JSONDecoder().decode([TrackSegment].self, from: Data(contentsOf: trackURL(id)))
    }

    func rename(_ id: UUID, to name: String) throws {
        guard let index = routes.firstIndex(where: { $0.id == id }) else { return }
        var summary = routes[index]
        summary.name = name
        try write(summary)
        routes[index] = summary
    }

    func delete(_ id: UUID) throws {
        try FileManager.default.removeItem(at: summaryURL(id))
        try? FileManager.default.removeItem(at: trackURL(id))
        routes.removeAll { $0.id == id }
    }

    static func thin(_ path: [Coordinate], to count: Int) -> [Coordinate] {
        guard path.count > count, count > 1 else { return path }
        return (0..<count).map { path[$0 * (path.count - 1) / (count - 1)] }
    }

    private func write(_ summary: RouteSummary) throws {
        try JSONEncoder().encode(summary).write(to: summaryURL(summary.id), options: .atomic)
    }

    private func summaryURL(_ id: UUID) -> URL { directory.appending(path: "\(id).scheda.json") }
    private func trackURL(_ id: UUID) -> URL { directory.appending(path: "\(id).punti.json") }
}
