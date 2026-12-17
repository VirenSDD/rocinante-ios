//
//  AppStoreScreenshots.swift
//  rocinanteUITests
//
//  Takes the App Store screenshots (R10). Skipped unless the runner has
//  SCREENSHOTS=1; see docs/app-store-listing.md.
//

import XCTest

@MainActor
final class AppStoreScreenshots: XCTestCase {

    private let rocinante = RocinanteApp()

    override func setUp() async throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENSHOTS"] == "1",
                          "Only for App Store screenshots")
    }

    func testTakeScreenshots() {
        rocinante.launch(transcript: "qué gigantes")
        rocinante.waitFor(rocinante.button("Empezar como Sancho Panza"))
        capture("1-catalogo")

        rocinante.goToSanchosFirstLine()
        rocinante.waitFor(rocinante.element(containing: "Te escucho"))
        capture("2-te-escucho")

        rocinante.tap("He terminado")
        rocinante.waitFor(rocinante.element(containing: "Aquellos que allí ves"))
        capture("3-te-da-la-replica")

        rocinante.launch()
        rocinante.startRehearsal(as: "Fraile")
        rocinante.tap("Ir a mi siguiente intervención")
        rocinante.waitFor(rocinante.element(containing: "19 líneas omitidas"))
        capture("4-papeles-pequenos")

        rocinante.launch()
        rocinante.tap("Opciones de Don Quijote — Los molinos y el vizcaíno")
        rocinante.tap("Editar")
        rocinante.waitFor(rocinante.button("Eliminar personaje Narrador"))
        capture("5-tus-guiones")
    }

    private func capture(_ name: String) {
        // Let the scrolling and the transitions finish.
        Thread.sleep(forTimeInterval: 1.5)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
