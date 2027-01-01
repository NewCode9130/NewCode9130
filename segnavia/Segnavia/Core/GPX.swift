import Foundation

/// Esporta nel formato GPX, letto da quasi tutte le app di escursionismo.
enum GPX {
    static func document(name: String, segments: [TrackSegment]) -> String {
        let dates = ISO8601DateFormatter()
        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Segnavia" xmlns="http://www.topografix.com/GPX/1/1">
        <trk><name>\(escape(name))</name>

        """
        for segment in segments where !segment.points.isEmpty {
            xml += "<trkseg>\n"
            for point in segment.points {
                xml += "<trkpt lat=\"\(point.coordinate.latitude)\" lon=\"\(point.coordinate.longitude)\">"
                if let altitude = point.altitude { xml += "<ele>\(altitude)</ele>" }
                xml += "<time>\(dates.string(from: point.time))</time></trkpt>\n"
            }
            xml += "</trkseg>\n"
        }
        return xml + "</trk>\n</gpx>\n"
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
