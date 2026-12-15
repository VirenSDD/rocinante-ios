//
//  RehearsalSmokeTests.swift
//  rocinanteUITests
//
//  The main path through the app (R12): launch → catalog → rehearse.
//

import XCTest

@MainActor
final class RehearsalSmokeTests: XCTestCase {

    private let rocinante = RocinanteApp()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testSayingALineMovesOn() {
        rocinante.launch(transcript: "qué gigantes")
        rocinante.goToSanchosFirstLine()
        rocinante.waitFor(rocinante.element(containing: "Te escucho"))
        rocinante.tap("He terminado")
        rocinante.waitFor(rocinante.element(containing: "Aquellos que allí ves"))
    }

    func testAWrongLineOffersARetry() {
        rocinante.launch(transcript: "buenas tardes")
        rocinante.goToSanchosFirstLine()
        rocinante.tap("He terminado")
        rocinante.waitFor(rocinante.element(containing: "No te he entendido"))
        rocinante.tap("Reintentar")
        rocinante.waitFor(rocinante.element(containing: "Te escucho"))
    }

    func testFinishingReturnsToTheCatalog() {
        rocinante.launch()
        rocinante.startRehearsal(as: "Fraile")
        rocinante.tap("Ir a mi siguiente intervención")
        rocinante.waitFor(rocinante.element(containing: "19 líneas omitidas"))
        rocinante.tap("Saltar")
        rocinante.waitFor(rocinante.element(containing: "Te escucho"))
        rocinante.tap("Saltar")
        rocinante.tap("Terminar ensayo")
        rocinante.waitFor(rocinante.element(containing: "Ensayo completado"))
        rocinante.tap("Volver al catálogo")
        rocinante.waitFor(rocinante.button("Empezar como Fraile"))
    }

    func testDeniedMicrophoneExplainsTheFix() {
        rocinante.launch(microphoneDenied: true)
        rocinante.goToSanchosFirstLine()
        rocinante.waitFor(rocinante.element(containing: "Rocinante necesita el micrófono"))
        rocinante.waitFor(rocinante.button("Abrir Ajustes"))
    }

    func testRenamingACharacter() {
        rocinante.launch()
        rocinante.tap("Opciones de Don Quijote — Los molinos y el vizcaíno")
        rocinante.tap("Editar")
        let name = rocinante.app.descendants(matching: .any)["Nombre del personaje Fraile"].firstMatch
        rocinante.waitFor(name)
        name.tap()
        // Return ends the edit; it must not end up in the name.
        name.typeText("X\n")
        rocinante.tap("Guardar")
        // The tap may put the cursor before or after the old name.
        let renamed = NSPredicate(format: "label IN %@", ["Empezar como FraileX", "Empezar como XFraile"])
        rocinante.waitFor(rocinante.app.buttons.matching(renamed).firstMatch)
    }

    func testCreatingAScript() {
        rocinante.launch()
        rocinante.tap("Crear un nuevo guion")
        let title = rocinante.app.textFields["Título del guion"]
        rocinante.waitFor(title)
        title.tap()
        title.typeText("Prueba")
        let role = rocinante.app.textFields["Nombre del nuevo personaje"]
        role.tap()
        role.typeText("Ana\n")
        rocinante.tap("Añadir línea")
        let line = rocinante.app.descendants(matching: .any)["Texto de la línea"].firstMatch
        rocinante.waitFor(line)
        line.tap()
        line.typeText("Hola")
        rocinante.tap("Guardar")
        rocinante.waitFor(rocinante.button("Empezar como Ana"))
    }
}
