import Foundation

/// Guida lungo un percorso già fatto: dove sei, quanto manca, verso dove andare.
struct RouteFollower {
    struct Guidance: Equatable {
        var isOnRoute: Bool
        /// Metri tra te e la linea del percorso.
        var distanceFromRoute: Double
        /// Metri ancora da fare lungo il percorso.
        var remaining: Double
        /// Il punto verso cui deve puntare la freccia.
        var target: Coordinate
        var hasArrived: Bool
    }

    static let arrivalDistance = 20.0
    private static let lookAhead = 25.0

    let path: [Coordinate]
    let length: Double
    /// Metri del percorso già fatti.
    private(set) var progress = 0.0

    private let cumulative: [Double]
    private var hasJoined = false
    private var isOff = false

    init(path: [Coordinate]) {
        self.path = path
        var total = 0.0
        var cumulative = path.isEmpty ? [] : [0.0]
        for (a, b) in zip(path, path.dropFirst()) {
            total += Geo.distance(a, b)
            cumulative.append(total)
        }
        self.cumulative = cumulative
        self.length = total
    }

    private struct Match {
        var lateral: Double
        var along: Double
        var point: Coordinate
    }

    mutating func update(position: Coordinate, accuracy: Double) -> Guidance? {
        let matches = matches(for: position)
        guard let nearest = matches.min(by: { $0.lateral < $1.lateral }) else { return nil }

        // Per rientrare bisogna avvicinarsi più di quanto serva per uscire:
        // così sul limite l'avviso non si accende e spegne di continuo.
        let tolerance = max(30, min(accuracy, 50)) * (isOff ? 0.7 : 1)
        let reachable = matches.filter { $0.lateral <= tolerance }

        guard let match = bestMatch(among: reachable, nearest: nearest) else {
            isOff = hasJoined
            return Guidance(isOnRoute: false,
                            distanceFromRoute: nearest.lateral,
                            remaining: length - (hasJoined ? progress : nearest.along),
                            target: nearest.point,
                            hasArrived: false)
        }

        hasJoined = true
        isOff = false
        progress = match.along
        let remaining = length - progress
        return Guidance(isOnRoute: true,
                        distanceFromRoute: match.lateral,
                        remaining: remaining,
                        target: coordinate(at: progress + Self.lookAhead),
                        hasArrived: remaining <= Self.arrivalDistance)
    }

    /// Un percorso può passare due volte nello stesso posto (andata e ritorno, anelli).
    /// Il punto più vicino da solo non basta: conta anche dove eravamo un attimo fa.
    private func bestMatch(among reachable: [Match], nearest: Match) -> Match? {
        guard hasJoined else {
            // Prima posizione: a parità di distanza vale il passaggio più vicino alla partenza.
            let close = reachable.filter { $0.lateral <= nearest.lateral + 10 }
            guard let first = close.min(by: { $0.along < $1.along }) else { return nil }
            return close
                .filter { $0.along <= first.along + 40 }
                .min { $0.lateral < $1.lateral }
        }
        let nearby = reachable.filter { $0.along >= progress - 100 && $0.along <= progress + 300 }
        if let match = nearby.min(by: { cost($0, 0.1) < cost($1, 0.1) }) { return match }
        return reachable.min { cost($0, 0.01) < cost($1, 0.01) }
    }

    private func cost(_ match: Match, _ weight: Double) -> Double {
        match.lateral + weight * abs(match.along - progress)
    }

    private func matches(for position: Coordinate) -> [Match] {
        guard path.count > 1 else {
            return path.map { Match(lateral: Geo.distance(position, $0), along: 0, point: $0) }
        }
        return path.indices.dropLast().map { i in
            let t = Geo.projection(of: position, onto: path[i], path[i + 1])
            let point = Geo.interpolate(path[i], path[i + 1], t)
            return Match(lateral: Geo.distance(position, point),
                         along: cumulative[i] + (cumulative[i + 1] - cumulative[i]) * t,
                         point: point)
        }
    }

    private func coordinate(at distance: Double) -> Coordinate {
        guard let i = cumulative.firstIndex(where: { $0 >= distance }) else { return path[path.count - 1] }
        guard i > 0 else { return path[0] }
        let step = cumulative[i] - cumulative[i - 1]
        return Geo.interpolate(path[i - 1], path[i], step > 0 ? (distance - cumulative[i - 1]) / step : 0)
    }

    /// Le due parti della linea da disegnare: quella già fatta e quella che manca.
    func split() -> (done: [Coordinate], ahead: [Coordinate]) {
        guard path.count > 1 else { return ([], path) }
        let here = coordinate(at: progress)
        let next = cumulative.firstIndex { $0 > progress } ?? path.count
        return (Array(path[..<next]) + [here], [here] + Array(path[next...]))
    }
}
