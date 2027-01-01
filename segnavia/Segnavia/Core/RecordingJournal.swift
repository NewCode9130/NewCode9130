import Foundation

/// Diario su disco della registrazione in corso: una riga per evento, scritta subito.
/// Se l'app viene chiusa o il telefono si spegne, il percorso fatto fin lì si recupera da qui.
struct RecordingJournal {
    enum Event: Codable {
        case start(Date)
        case point(TrackPoint)
        case pause(Date)
    }

    let url: URL

    func append(_ event: Event) throws {
        // L'a capo sta davanti: una riga rimasta a metà non rovina quella successiva.
        var line = Data("\n".utf8)
        line.append(try JSONEncoder().encode(event))
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try Data().write(to: url)
        }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: line)
    }

    /// Ricostruisce la registrazione interrotta, già in pausa. `nil` se non c'è nulla da recuperare.
    func recover() -> Recording? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        var recording = Recording()
        for line in data.split(separator: UInt8(ascii: "\n")) {
            switch try? decoder.decode(Event.self, from: Data(line)) {
            case .start(let date): recording.start(at: date)
            case .point(let point): recording.append(point)
            case .pause(let date): recording.pause(at: date)
            case nil: continue
            }
        }
        if recording.isActive, let segment = recording.segments.last {
            // Non sappiamo quando l'app si è chiusa: l'ultimo punto è l'ultima cosa certa.
            recording.pause(at: segment.points.last?.time ?? segment.start)
        }
        return recording.pointCount > 0 ? recording : nil
    }

    func clear() {
        try? FileManager.default.removeItem(at: url)
    }
}
