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
        try auditInEveryStyle(onStage: true) { rocinante.startRehearsal(as: "Sancho Panza") }
    }

    func testListening() throws {
        try auditInEveryStyle(transcript: "qué gigantes", onStage: true) {
            rocinante.goToSanchosFirstLine()
            rocinante.waitFor(rocinante.button("He terminado"))
        }
    }

    func testMismatch() throws {
        try auditInEveryStyle(transcript: "buenas tardes", onStage: true, scrolledAway: ["DON QUIJOTE"]) {
            rocinante.goToSanchosFirstLine()
            rocinante.tap("He terminado")
            rocinante.waitFor(rocinante.button("Reintentar"))
        }
    }

    func testFailure() throws {
        try auditInEveryStyle(microphoneDenied: true, onStage: true) {
            rocinante.goToSanchosFirstLine()
            rocinante.waitFor(rocinante.button("Abrir Ajustes"))
        }
    }

    func testFinished() throws {
        // "Ensayo completado" is also the phase label at the top.
        try auditInEveryStyle(onStage: true, scrolledAway: ["19 líneas omitidas", "Ensayo completado"]) {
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
    private func isExempt(_ issue: XCUIAccessibilityAuditIssue, onStage: Bool, scrolledAway: Set<String>) -> Bool {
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
        // On the stage the audit misjudges small text next to the curtains:
        // it reads the velvet as the background. Measure what is drawn
        // instead, and keep the issue if that is below 4.5:1.
        if onStage, issue.auditType == .contrast,
           let ratio = measuredContrast(of: element.frame) {
            print("CONTRAST|\(name)|\(element.label)|\(String(format: "%.1f", ratio)):1")
            return ratio >= 4.5
        }
        // Single-line fields scroll their text instead of wrapping it.
        return issue.auditType == .textClipped && element.elementType == .textField
    }

    private func auditInEveryStyle(
        transcript: String? = nil,
        microphoneDenied: Bool = false,
        onStage: Bool = false,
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
                    if self.isExempt(issue, onStage: onStage, scrolledAway: scrolledAway) { return true }
                    print("AUDIT|\(self.name)|\(style.name)|\(issue.compactDescription)|\(issue.element?.debugDescription.split(separator: "\n").first(where: { $0.contains("label") || $0.contains("→") }) ?? "no element")|\(issue.element?.label ?? "-")|\(issue.element?.frame ?? .zero)")
                    return false
                }
            }
        }
    }

    /// The contrast ratio between the text and the background inside
    /// `frame`, read from a fresh screenshot: the background is the median
    /// luminance, the text the extreme on the other side of it. Returns nil
    /// when the frame isn't fully on screen.
    private func measuredContrast(of frame: CGRect) -> Double? {
        let screen = rocinante.app.frame
        guard !frame.isEmpty, screen.contains(frame),
              let image = rocinante.app.screenshot().image.cgImage else { return nil }
        let scale = CGFloat(image.width) / screen.width
        let crop = CGRect(x: frame.minX * scale, y: frame.minY * scale,
                          width: frame.width * scale, height: frame.height * scale).integral
        guard let region = image.cropping(to: crop) else { return nil }

        let width = region.width, height = region.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: &pixels, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.draw(region, in: CGRect(x: 0, y: 0, width: width, height: height))

        func linear(_ c: UInt8) -> Double {
            let v = Double(c) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        var luminances = stride(from: 0, to: pixels.count, by: 4).map { i in
            0.2126 * linear(pixels[i]) + 0.7152 * linear(pixels[i + 1]) + 0.0722 * linear(pixels[i + 2])
        }
        guard !luminances.isEmpty else { return nil }
        luminances.sort()
        let background = luminances[luminances.count / 2]
        let darkest = luminances[luminances.count / 50]
        let lightest = luminances[luminances.count - 1 - luminances.count / 50]
        let text = abs(lightest - background) > abs(background - darkest) ? lightest : darkest
        return (max(text, background) + 0.05) / (min(text, background) + 0.05)
    }
}
