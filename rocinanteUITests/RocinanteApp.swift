//
//  RocinanteApp.swift
//  rocinanteUITests
//
//  Launches the app in UI-test mode (see `UITestSupport` in the app) and
//  names the steps the tests share.
//

import XCTest

@MainActor
struct RocinanteApp {

    let app = XCUIApplication()

    /// - Parameters:
    ///   - transcript: what the microphone hears on the user's lines.
    ///   - largestText: launches at the largest accessibility text size (AX5).
    func launch(transcript: String? = nil, microphoneDenied: Bool = false,
                largestText: Bool = false, dark: Bool = false) {
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        if largestText {
            app.launchArguments += [
                "-UIPreferredContentSizeCategoryName",
                "UICTContentSizeCategoryAccessibilityXXXL"
            ]
        }
        app.launchEnvironment = [:]
        if let transcript { app.launchEnvironment["UITEST_TRANSCRIPT"] = transcript }
        if microphoneDenied { app.launchEnvironment["UITEST_MIC_DENIED"] = "1" }
        if dark { app.launchEnvironment["UITEST_DARK"] = "1" }
        app.launch()
    }

    func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    /// Any element whose label contains `text`.
    func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func waitFor(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing: \(element)", file: file, line: line)
    }

    func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = button(label)
        waitFor(target, file: file, line: line)
        var swipes = 0
        while !target.isHittable, swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        target.tap()
    }

    func startRehearsal(as role: String) {
        tap("Empezar como \(role)")
        waitFor(element(containing: "Hablando…"))
    }

    /// From the opening line to Sancho's first line ("¿Qué gigantes?").
    func goToSanchosFirstLine() {
        startRehearsal(as: "Sancho Panza")
        tap("Ir a mi siguiente intervención")
        // The cue is Don Quijote's line, right before Sancho's.
        waitFor(element(containing: "La ventura va guiando"))
        tap("Saltar")
    }
}
