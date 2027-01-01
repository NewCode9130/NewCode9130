import XCTest
@testable import Segnavia

/// Punto a `east` metri a est e `north` metri a nord di un'origine fissa.
private func at(_ east: Double, _ north: Double) -> Coordinate {
    let lat = 41.9, perDegree = Geo.earthRadius * .pi / 180
    return Coordinate(latitude: lat + north / perDegree,
                      longitude: 12.48 + east / (perDegree * cos(lat.radians)))
}

private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func fix(_ east: Double, _ north: Double, after seconds: Double, accuracy: Double = 5) -> TrackPoint {
    TrackPoint(coordinate: at(east, north), altitude: 20, accuracy: accuracy, time: t0 + seconds)
}

final class RecordingTests: XCTestCase {
    private func add(_ point: TrackPoint, to recording: inout Recording) {
        if recording.accepts(point) { recording.append(point) }
    }

    func testMeasuresTheWalk() {
        var recording = Recording()
        recording.start(at: t0)
        for i in 0...10 { add(fix(Double(i) * 10, 0, after: Double(i) * 7), to: &recording) }
        XCTAssertEqual(recording.pointCount, 11)
        XCTAssertEqual(recording.distance, 100, accuracy: 0.5)
        XCTAssertEqual(recording.duration(at: t0 + 70), 70)
    }

    func testStandingStillAddsNothing() {
        var recording = Recording()
        recording.start(at: t0)
        for i in 0..<100 { add(fix(i.isMultiple(of: 2) ? 0 : 3, 0, after: Double(i)), to: &recording) }
        XCTAssertEqual(recording.distance, 0)
    }

    func testRejectsUnreliableFixes() {
        var recording = Recording()
        recording.start(at: t0)
        XCTAssertFalse(recording.accepts(fix(0, 0, after: -60)), "posizione vecchia in memoria")
        XCTAssertFalse(recording.accepts(fix(0, 0, after: 1, accuracy: 80)), "imprecisa")
        XCTAssertFalse(recording.accepts(fix(0, 0, after: 1, accuracy: -1)), "non valida")
        recording.append(fix(0, 0, after: 1))
        XCTAssertFalse(recording.accepts(fix(2000, 0, after: 2)), "salto impossibile")
        XCTAssertTrue(recording.accepts(fix(20, 0, after: 2)))
    }

    func testPauseDoesNotCount() {
        var recording = Recording()
        recording.start(at: t0)
        add(fix(0, 0, after: 1), to: &recording)
        add(fix(50, 0, after: 30), to: &recording)
        recording.pause(at: t0 + 30)
        XCTAssertFalse(recording.accepts(fix(100, 0, after: 60)))
        recording.start(at: t0 + 100)
        add(fix(500, 0, after: 101), to: &recording)
        add(fix(550, 0, after: 130), to: &recording)
        XCTAssertEqual(recording.distance, 100, accuracy: 0.5)
        XCTAssertEqual(recording.duration(at: t0 + 130), 60)
    }
}

final class JournalTests: XCTestCase {
    private let journal = RecordingJournal(
        url: .temporaryDirectory.appending(path: "\(UUID())/in-corso.jsonl"))

    func testRecoversAnInterruptedRecording() throws {
        XCTAssertNil(journal.recover())
        try journal.append(.start(t0))
        try journal.append(.point(fix(0, 0, after: 1)))
        try journal.append(.point(fix(100, 0, after: 60)))
        // Telefono spento a metà di una scrittura.
        let handle = try FileHandle(forWritingTo: journal.url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("\n{\"point\":{\"_0".utf8))
        try handle.close()

        let recovered = try XCTUnwrap(journal.recover())
        XCTAssertFalse(recovered.isActive)
        XCTAssertEqual(recovered.pointCount, 2)
        XCTAssertEqual(recovered.distance, 100, accuracy: 0.5)
        XCTAssertEqual(recovered.duration(at: t0 + 9999), 60)

        // Si continua sullo stesso diario: la riga rotta non deve rovinare le nuove.
        try journal.append(.start(t0 + 200))
        try journal.append(.point(fix(110, 0, after: 201)))
        XCTAssertEqual(journal.recover()?.pointCount, 3)

        journal.clear()
        XCTAssertNil(journal.recover())
    }
}

@MainActor
final class StoreTests: XCTestCase {
    func testSaveReloadRenameDelete() throws {
        let directory = URL.temporaryDirectory.appending(path: "\(UUID())")
        var recording = Recording()
        recording.start(at: t0)
        for i in 0..<500 { recording.append(fix(Double(i) * 10, 0, after: Double(i))) }
        recording.pause(at: t0 + 500)

        let saved = try RouteStore(directory: directory).save(recording, name: "Bosco")
        let store = RouteStore(directory: directory)
        XCTAssertEqual(store.routes, [saved])
        XCTAssertEqual(saved.preview.count, 80)
        XCTAssertEqual(try store.segments(of: saved.id), recording.segments)

        try store.rename(saved.id, to: "Bosco vecchio")
        XCTAssertEqual(RouteStore(directory: directory).routes.first?.name, "Bosco vecchio")
        try store.delete(saved.id)
        XCTAssertTrue(RouteStore(directory: directory).routes.isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
    }
}

final class FollowerTests: XCTestCase {
    private func line(_ corners: [(Double, Double)], step: Double = 10) -> [Coordinate] {
        var path = [at(corners[0].0, corners[0].1)]
        for (a, b) in zip(corners, corners.dropFirst()) {
            let length = hypot(b.0 - a.0, b.1 - a.1)
            for i in 1...Int(length / step) {
                let t = Double(i) * step / length
                path.append(at(a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t))
            }
        }
        return path
    }

    func testGuidesAlongTheRoute() throws {
        var follower = RouteFollower(path: line([(0, 0), (200, 0), (200, 200)]))
        XCTAssertEqual(follower.length, 400, accuracy: 1)
        let start = try XCTUnwrap(follower.update(position: at(0, 4), accuracy: 5))
        XCTAssertTrue(start.isOnRoute)
        XCTAssertEqual(start.remaining, 400, accuracy: 1)
        XCTAssertEqual(Geo.bearing(from: at(0, 0), to: start.target), 90, accuracy: 1)

        let corner = try XCTUnwrap(follower.update(position: at(200, 0), accuracy: 5))
        XCTAssertEqual(Geo.bearing(from: at(200, 0), to: corner.target), 0, accuracy: 1)

        let end = try XCTUnwrap(follower.update(position: at(200, 190), accuracy: 5))
        XCTAssertTrue(end.hasArrived)
    }

    func testReportsLeavingAndRejoining() throws {
        var follower = RouteFollower(path: line([(0, 0), (500, 0)]))
        _ = follower.update(position: at(100, 0), accuracy: 5)
        let off = try XCTUnwrap(follower.update(position: at(150, 80), accuracy: 5))
        XCTAssertFalse(off.isOnRoute)
        XCTAssertEqual(off.distanceFromRoute, 80, accuracy: 1)
        XCTAssertEqual(Geo.bearing(from: at(150, 80), to: off.target), 180, accuracy: 1)
        XCTAssertFalse(try XCTUnwrap(follower.update(position: at(150, 25), accuracy: 5)).isOnRoute)
        XCTAssertTrue(try XCTUnwrap(follower.update(position: at(160, 10), accuracy: 5)).isOnRoute)
    }

    /// In un anello partenza e arrivo coincidono: non deve dire "arrivato" appena si parte.
    func testLoopDoesNotArriveAtTheStart() throws {
        let loop = line([(0, 0), (200, 0), (200, 200), (0, 200), (0, 0)])
        var follower = RouteFollower(path: loop)
        for (index, position) in loop.enumerated() {
            let guidance = try XCTUnwrap(follower.update(position: position, accuracy: 5))
            XCTAssertEqual(guidance.hasArrived, index >= loop.count - 3, "punto \(index)")
        }
    }

    /// Andata e ritorno sulla stessa strada, con il GPS che sbanda di qualche metro.
    func testOutAndBackKeepsTheRightDirection() throws {
        let path = line([(0, 0), (600, 0), (600, 6), (0, 6)], step: 6)
        var follower = RouteFollower(path: path)
        for x in stride(from: 0.0, through: 500, by: 5) {
            _ = follower.update(position: at(x, x.truncatingRemainder(dividingBy: 10) == 0 ? 0 : 6), accuracy: 8)
            XCTAssertEqual(follower.progress, x, accuracy: 15)
        }
        for x in stride(from: 505.0, through: 600, by: 5) { _ = follower.update(position: at(x, 0), accuracy: 8) }
        for x in stride(from: 595.0, through: 0, by: -5) { _ = follower.update(position: at(x, 6), accuracy: 8) }
        XCTAssertGreaterThan(follower.progress, follower.length - 20)
    }

    func testSplitCoversTheWholeRoute() {
        let path = line([(0, 0), (100, 0)])
        var follower = RouteFollower(path: path)
        _ = follower.update(position: at(45, 0), accuracy: 5)
        let (done, ahead) = follower.split()
        XCTAssertEqual(done.first, path.first)
        XCTAssertEqual(done.last, ahead.first)
        XCTAssertEqual(ahead.last, path.last)
        XCTAssertEqual(done.count + ahead.count, path.count + 2)
    }

    func testDegenerateRoutes() {
        var empty = RouteFollower(path: [])
        XCTAssertNil(empty.update(position: at(0, 0), accuracy: 5))
        XCTAssertTrue(empty.split().ahead.isEmpty)
        var repeated = RouteFollower(path: [at(0, 0), at(0, 0), at(50, 0)])
        XCTAssertEqual(repeated.update(position: at(0, 0), accuracy: 5)?.remaining ?? 0, 50, accuracy: 1)
    }
}

final class GPXTests: XCTestCase {
    func testIsValidXMLWithEveryPoint() {
        let segment = TrackSegment(start: t0, end: t0 + 10, points: [fix(0, 0, after: 0), fix(10, 0, after: 5)])
        let xml = GPX.document(name: "Casa & <bosco>", segments: [segment, segment])
        XCTAssertTrue(XMLParser(data: Data(xml.utf8)).parse())
        XCTAssertEqual(xml.components(separatedBy: "<trkpt").count - 1, 4)
        XCTAssertEqual(xml.components(separatedBy: "<trkseg>").count - 1, 2)
    }
}
