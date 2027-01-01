import CoreLocation
import XCTest

/// Una passeggiata intera con il GPS simulato, in un parco pubblico di Roma.
final class WalkTests: XCTestCase {
    private let app = XCUIApplication()
    private typealias Place = (east: Double, north: Double)

    override func setUp() { continueAfterFailure = false }

    private func stand(_ place: Place, course: Double = 0) {
        let origin = CLLocationCoordinate2D(latitude: 41.9136, longitude: 12.4850)
        let perDegree = 111_195.0
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(
            coordinate: CLLocationCoordinate2D(
                latitude: origin.latitude + place.north / perDegree,
                longitude: origin.longitude + place.east / (perDegree * cos(origin.latitude * .pi / 180))),
            altitude: 50, horizontalAccuracy: 5, verticalAccuracy: 5,
            course: course, speed: 8, timestamp: .now))
        Thread.sleep(forTimeInterval: 1.2)
    }

    private func walk(from a: Place, to b: Place, steps: Int) {
        let course = (atan2(b.east - a.east, b.north - a.north) * 180 / .pi + 360)
            .truncatingRemainder(dividingBy: 360)
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            stand((a.east + (b.east - a.east) * t, a.north + (b.north - a.north) * t), course: course)
        }
    }

    private func photo(_ name: String) {
        Thread.sleep(forTimeInterval: 2)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func text(_ text: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func testRecordSaveAndRetrace() {
        stand((0, 0))
        app.launch()
        app.buttons["Registra percorso"].firstMatch.tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            alert.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'While Using'")).firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Pausa"].waitForExistence(timeout: 10))

        walk(from: (0, 0), to: (0, 120), steps: 8)
        // L'app passa in secondo piano, come con lo schermo bloccato: deve continuare a registrare.
        XCUIDevice.shared.press(.home)
        walk(from: (0, 120), to: (140, 120), steps: 8)
        app.activate()
        photo("1-registrazione")
        XCTAssertTrue(text("2").exists)

        // L'app viene chiusa di colpo: il percorso fatto fin qui deve esserci ancora.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Continua"].waitForExistence(timeout: 10))
        photo("2-recuperata")
        app.buttons["Continua"].tap()
        stand((140, 120))
        walk(from: (140, 120), to: (220, 220), steps: 8)
        app.buttons["Fine"].tap()

        let name = app.textFields["nome"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        photo("3-salvataggio")
        name.tap()
        name.typeText("Giro nel parco")
        app.buttons["Salva"].tap()

        let back = app.buttons["Torna indietro alla partenza"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        // 120 + 140 + 128 metri: se mancasse il tratto in secondo piano sarebbero molti meno.
        let distance = app.staticTexts.matching(NSPredicate(format: "label MATCHES '.*3[789][0-9] m'")).firstMatch
        let combined = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label MATCHES '.*3[789][0-9] m.*'")).firstMatch
        XCTAssertTrue(distance.exists || combined.exists, app.debugDescription)
        photo("4-dettaglio")

        back.tap()
        stand((220, 220), course: 218)
        XCTAssertTrue(text("Sei sul percorso").waitForExistence(timeout: 10))
        walk(from: (220, 220), to: (140, 120), steps: 6)
        photo("5-guida")
        walk(from: (140, 120), to: (100, 40), steps: 3)
        XCTAssertTrue(text("Sei fuori percorso").waitForExistence(timeout: 5))
        photo("6-fuori-percorso")
        walk(from: (100, 40), to: (80, 120), steps: 3)
        XCTAssertTrue(text("Sei sul percorso").waitForExistence(timeout: 5))
        walk(from: (80, 120), to: (0, 120), steps: 5)
        walk(from: (0, 120), to: (0, 0), steps: 7)
        XCTAssertTrue(text("Sei arrivato").waitForExistence(timeout: 5))
        photo("7-arrivo")
        app.buttons["Chiudi"].tap()

        XCTAssertTrue(back.waitForExistence(timeout: 5))
        app.navigationBars.buttons["Percorsi"].tap()
        XCTAssertTrue(text("Giro nel parco").waitForExistence(timeout: 5))
        photo("8-elenco")
    }
}
