//
//  AccessibilityAuditTests.swift
//  rocinanteUITests
//
//  Runs Xcode's accessibility audit on every screen (T19), in light and
//  dark, and at the largest accessibility text size.
//

import XCTest

@MainActor
final class AccessibilityAuditTests: XCTestCase {

    private let rocinante = RocinanteApp()

    override func setUp() async throws {
        // Report every issue on a screen, not just the first one.
        continueAfterFailure = true
    }

    // MARK: - Screens

    func testCatalog() throws {
        try auditInEveryStyle { rocinante.waitFor(rocinante.button("Empezar como Fraile")) }
    }

    func testAbout() throws {
        try auditInEveryStyle {
            rocinante.tap("Acerca de Rocinante")
            rocinante.waitFor(rocinante.button("Listo"))
        }
    }

    func testNewScript() throws {
        try auditInEveryStyle {
            rocinante.tap("Crear un nuevo guion")
            rocinante.waitFor(rocinante.button("Guardar"))
        }
    }

    func testEditScript() throws {
        try auditInEveryStyle {
            rocinante.tap("Opciones de Don Quijote — Los molinos y el vizcaíno")
            rocinante.tap("Editar")
            rocinante.waitFor(rocinante.button("Eliminar personaje Narrador"))
        }
    }

    func testAppSpeaking() throws {
        try auditInEveryStyle { rocinante.startRehearsal(as: "Sancho Panza") }
    }

    func testListening() throws {
        try auditInEveryStyle(transcript: "qué gigantes") {
            rocinante.goToSanchosFirstLine()
            rocinante.waitFor(rocinante.button("He terminado"))
        }
    }

    func testMismatch() throws {
        try auditInEveryStyle(transcript: "buenas tardes", scrolledAway: ["DON QUIJOTE"]) {
            rocinante.goToSanchosFirstLine()
            rocinante.tap("He terminado")
            rocinante.waitFor(rocinante.button("Reintentar"))
        }
    }

    func testFailure() throws {
        try auditInEveryStyle(microphoneDenied: true) {
            rocinante.goToSanchosFirstLine()
            rocinante.waitFor(rocinante.button("Abrir Ajustes"))
        }
    }

    func testFinished() throws {
        // "Ensayo completado" is also the phase label at the top.
        try auditInEveryStyle(scrolledAway: ["19 líneas omitidas", "Ensayo completado"]) {
            rocinante.startRehearsal(as: "Fraile")
            rocinante.tap("Ir a mi siguiente intervención")
            rocinante.waitFor(rocinante.element(containing: "19 líneas omitidas"))
            rocinante.tap("Saltar")
            rocinante.waitFor(rocinante.button("He terminado"))
            rocinante.tap("Saltar")
            rocinante.tap("Terminar ensayo")
            rocinante.waitFor(rocinante.button("Repetir"))
        }
    }

    // MARK: - Helpers

    private struct Style {
        let name: String
        var dark = false
        var largestText = false

        /// At AX5 the text is already at its largest, and the colours are the
        /// ones the light run checks; what matters is that everything fits.
        var auditTypes: XCUIAccessibilityAuditType {
            largestText ? [.textClipped, .hitRegion, .sufficientElementDescription, .trait] : .all
        }
    }

    private let styles = [
        Style(name: "light"),
        Style(name: "dark", dark: true),
        Style(name: "AX5", largestText: true)
    ]

    /// Issues the app can't act on. Keep this list short and explained;
    /// `docs/accessibility.md` covers how each one is checked by hand.
    ///
    /// - Parameter scrolledAway: labels of text that has scrolled under the
    ///   navigation bar. The audit still judges it, at its old position in
    ///   the upper half of the screen.
    private func isExempt(_ issue: XCUIAccessibilityAuditIssue, scrolledAway: Set<String>) -> Bool {
        // The audit enlarges the text in place, which scrolls bubbles away
        // and swaps the button layout, so it loses track of text that does
        // grow. Text that doesn't grow at all ("unsupported") still fails.
        if issue.auditType == .dynamicType, issue.compactDescription.contains("partially") {
            return true
        }
        guard let element = issue.element else { return false }
        // iOS draws the navigation bar: it caps its text size (with the large
        // content viewer instead), truncates titles and picks glass colours.
        if [.dynamicType, .textClipped, .contrast].contains(issue.auditType) {
            let frame = element.frame
            let bars = rocinante.app.navigationBars.allElementsBoundByIndex
            if bars.contains(where: { $0.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) }) {
                return true
            }
        }
        if [.textClipped, .contrast].contains(issue.auditType),
           scrolledAway.contains(element.label),
           element.frame.maxY < rocinante.app.frame.midY {
            return true
        }
        // Single-line fields scroll their text instead of wrapping it.
        return issue.auditType == .textClipped && element.elementType == .textField
    }

    private func auditInEveryStyle(
        transcript: String? = nil,
        microphoneDenied: Bool = false,
        scrolledAway: Set<String> = [],
        reach: () -> Void
    ) throws {
        for style in styles {
            try XCTContext.runActivity(named: style.name) { activity in
                rocinante.launch(transcript: transcript,
                                 microphoneDenied: microphoneDenied,
                                 largestText: style.largestText,
                                 dark: style.dark)
                reach()
                let screenshot = XCTAttachment(screenshot: rocinante.app.screenshot())
                screenshot.name = "\(name) \(style.name)"
                screenshot.lifetime = .keepAlways
                activity.add(screenshot)

                try rocinante.app.performAccessibilityAudit(for: style.auditTypes) { issue in
                    if self.isExempt(issue, scrolledAway: scrolledAway) { return true }
                    print("AUDIT|\(self.name)|\(style.name)|\(issue.compactDescription)|\(issue.element?.debugDescription.split(separator: "\n").first(where: { $0.contains("label") || $0.contains("→") }) ?? "no element")|\(issue.element?.label ?? "-")|\(issue.element?.frame ?? .zero)")
                    return false
                }
            }
        }
    }
}
