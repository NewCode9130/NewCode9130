import Foundation

struct Coordinate: Codable, Hashable {
    var latitude: Double
    var longitude: Double
}

/// Un punto registrato dal GPS.
struct TrackPoint: Codable, Hashable {
    var coordinate: Coordinate
    var altitude: Double?
    /// Raggio di incertezza in metri, come dichiarato dal GPS.
    var accuracy: Double
    var time: Date
}

enum Geo {
    static let earthRadius = 6_371_000.0

    /// Distanza in metri (formula dell'emisenoverso).
    static func distance(_ a: Coordinate, _ b: Coordinate) -> Double {
        let lat1 = a.latitude.radians, lat2 = b.latitude.radians
        let dLat = lat2 - lat1
        let dLon = (b.longitude - a.longitude).radians
        let h = pow(sin(dLat / 2), 2) + cos(lat1) * cos(lat2) * pow(sin(dLon / 2), 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// Direzione da `a` verso `b` in gradi: 0 = nord, 90 = est.
    static func bearing(from a: Coordinate, to b: Coordinate) -> Double {
        let lat1 = a.latitude.radians, lat2 = b.latitude.radians
        let dLon = (b.longitude - a.longitude).radians
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return (atan2(y, x).degrees + 360).truncatingRemainder(dividingBy: 360)
    }

    static func interpolate(_ a: Coordinate, _ b: Coordinate, _ t: Double) -> Coordinate {
        Coordinate(latitude: a.latitude + (b.latitude - a.latitude) * t,
                   longitude: a.longitude + (b.longitude - a.longitude) * t)
    }

    /// Quanto lungo il tratto a→b (da 0 a 1) cade il punto più vicino a `p`.
    /// Su tratti brevi come quelli di un percorso la Terra si può considerare piatta.
    static func projection(of p: Coordinate, onto a: Coordinate, _ b: Coordinate) -> Double {
        let scale = cos(p.latitude.radians)
        let dx = (b.longitude - a.longitude) * scale
        let dy = b.latitude - a.latitude
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return 0 }
        let px = (p.longitude - a.longitude) * scale
        let py = p.latitude - a.latitude
        return min(1, max(0, (px * dx + py * dy) / lengthSquared))
    }
}

extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}
