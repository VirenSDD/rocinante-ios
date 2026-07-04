//
//  RehearsalViewModelTests.swift
//  rocinanteTests
//
//  Unit tests for `RehearsalViewModel`. Drives the state machine with the
//  in-memory mocks under `Mocks/`, so nothing here touches AVFoundation,
//  Speech or NaturalLanguage.
//

import XCTest
@testable import rocinante

@MainActor
final class RehearsalViewModelTests: XCTestCase {

    // MARK: - Fixtures

    /// Three-line script alternating `quijote` (l1, l3) and `sancho` (l2).
    /// Choosing `userRoleId == "quijote"` makes the first turn the user's;
    /// choosing `"sancho"` makes the first turn the app's.
    private static func makeTestScript() -> Script {
        Script(
            id: "test-script",
            title: "Test Scene",
            language: "es-ES",
            roles: [
                Role(id: "quijote", name: "Don Quijote"),
                Role(id: "sancho", name: "Sancho Panza")
            ],
            lines: [
                ScriptLine(id: "l1", roleId: "quijote", text: "Línea uno", order: 0),
                ScriptLine(id: "l2", roleId: "sancho", text: "Línea dos", order: 1),
                ScriptLine(id: "l3", roleId: "quijote", text: "Línea tres", order: 2)
            ],
            userRoleId: "quijote"
        )
    }

    private struct SUT {
        let viewModel: RehearsalViewModel
        let repository: MockScriptRepository
        let transcriber: MockAudioTranscriptionService
        let speaker: MockTextToSpeechService
        let semantic: MockSemanticComparisonService
    }

    private func makeSUT() -> SUT {
        let repository = MockScriptRepository(scriptToReturn: Self.makeTestScript())
        let transcriber = MockAudioTranscriptionService()
        let speaker = MockTextToSpeechService()
        let semantic = MockSemanticComparisonService()
        let viewModel = RehearsalViewModel(
            scriptRepository: repository,
            transcriber: transcriber,
            speaker: speaker,
            semanticComparator: semantic
        )
        return SUT(
            viewModel: viewModel,
            repository: repository,
            transcriber: transcriber,
            speaker: speaker,
            semantic: semantic
        )
    }

    // MARK: - Helpers

    /// Polls a condition on the MainActor until it holds or the timeout fires.
    /// Used to wait for VM state transitions that aren't directly hooked by a mock.
    private func waitFor(
        timeout: TimeInterval = 1.0,
        pollInterval: Duration = .milliseconds(20),
        _ description: String,
        file: StaticString = #filePath,
        line: UInt = #line,
        condition: @MainActor @escaping () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try? await Task.sleep(for: pollInterval)
        }
        XCTFail("Timed out waiting for: \(description)", file: file, line: line)
    }

    // MARK: - Tests

    /// Loading the script populates `script`, `currentLine` and lets the VM
    /// drive forward into the first turn. We verify by waiting for the
    /// listening session to open (user plays "quijote", line one is theirs).
    func test_startRehearsal_loadsScript() async {
        let sut = makeSUT()

        let listeningStarted = expectation(description: "Listening session started")
        sut.transcriber.onStart = { _ in listeningStarted.fulfill() }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")

        await fulfillment(of: [listeningStarted], timeout: 1.0)

        XCTAssertEqual(sut.repository.loadScriptCallCount, 1)
        XCTAssertNotNil(sut.viewModel.script)
        XCTAssertEqual(sut.viewModel.script?.id, "test-script")
        XCTAssertEqual(sut.viewModel.script?.title, "Test Scene")
        XCTAssertEqual(sut.viewModel.script?.userRoleId, "quijote")
        XCTAssertEqual(sut.viewModel.currentLine?.id, "l1")
        XCTAssertEqual(sut.viewModel.currentLine?.text, "Línea uno")
    }

    /// When the first line belongs to the app (user plays "sancho"), the VM
    /// must call `speak(text:language:)` on the TTS service with the right
    /// content and language.
    func test_appTurn_invokesTTS() async {
        let sut = makeSUT()

        let ttsCalled = expectation(description: "TTS speak called")
        sut.speaker.onSpeak = { _, _ in ttsCalled.fulfill() }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "sancho")

        await fulfillment(of: [ttsCalled], timeout: 1.0)

        XCTAssertEqual(sut.speaker.speakCallCount, 1)
        XCTAssertEqual(sut.speaker.spokenTexts.first, "Línea uno")
        XCTAssertEqual(sut.speaker.spokenLanguages.first, "es-ES")
        XCTAssertEqual(sut.transcriber.startCallCount, 0,
                       "Audio listening must not start on an app turn")
    }

    /// User says line one, semantic service returns 0.85 (>= 0.80 threshold).
    /// VM must stop the mic and advance — confirmed because line two belongs
    /// to the app and we observe the TTS being asked to speak it.
    func test_userTurn_highSimilarity_advancesLine() async {
        let sut = makeSUT()
        sut.semantic.similarityToReturn = 0.85

        let listeningStarted = expectation(description: "Audio listening started")
        sut.transcriber.onStart = { _ in listeningStarted.fulfill() }

        let nextLineSpoken = expectation(description: "App speaks line two")
        sut.speaker.onSpeak = { text, _ in
            if text == "Línea dos" { nextLineSpoken.fulfill() }
        }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [listeningStarted], timeout: 1.0)

        // Simulate the user finishing their line.
        sut.transcriber.emit(text: "Línea uno", isFinal: true)

        await fulfillment(of: [nextLineSpoken], timeout: 1.0)

        XCTAssertEqual(sut.semantic.callCount, 1)
        XCTAssertEqual(sut.semantic.receivedExpected.first, "Línea uno")
        XCTAssertEqual(sut.semantic.receivedSpoken.first, "Línea uno")
        XCTAssertEqual(sut.semantic.receivedLanguages.first, "es-ES")
        XCTAssertEqual(sut.transcriber.stopCallCount, 1,
                       "VM must stop the mic before advancing")
        XCTAssertEqual(sut.viewModel.currentLine?.id, "l2")
        XCTAssertEqual(sut.speaker.speakCallCount, 1)
    }

    /// User says something, semantic returns 0.40 (< 0.80 threshold).
    /// VM must stay on line one, transition to `.mismatch`, and NOT auto-retry
    /// (the UI decides when to call `processNextLine()` again).
    func test_userTurn_lowSimilarity_staysOnLine() async {
        let sut = makeSUT()
        sut.semantic.similarityToReturn = 0.40

        let listeningStarted = expectation(description: "Audio listening started")
        sut.transcriber.onStart = { _ in listeningStarted.fulfill() }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [listeningStarted], timeout: 1.0)

        sut.transcriber.emit(text: "algo distinto", isFinal: true)

        await waitFor("phase becomes .mismatch") {
            if case .mismatch = sut.viewModel.phase { return true }
            return false
        }

        XCTAssertEqual(sut.semantic.callCount, 1)

        guard case let .mismatch(similarity, transcript) = sut.viewModel.phase else {
            XCTFail("Expected .mismatch, got \(sut.viewModel.phase)")
            return
        }
        XCTAssertEqual(similarity, 0.40, accuracy: 0.001)
        XCTAssertEqual(transcript, "algo distinto")

        XCTAssertEqual(sut.viewModel.currentLine?.id, "l1",
                       "VM must stay on line one after a mismatch")
        XCTAssertEqual(sut.transcriber.startCallCount, 1,
                       "VM must NOT auto-restart listening after a mismatch")
        XCTAssertEqual(sut.transcriber.stopCallCount, 1)
        XCTAssertEqual(sut.speaker.speakCallCount, 0,
                       "App must not have spoken any line yet")
    }
}
