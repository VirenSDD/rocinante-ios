//
//  RehearsalViewModelTests.swift
//  rocinanteTests
//
//  Unit tests for `RehearsalViewModel`. Drives the state machine with the
//  in-memory mocks under `Mocks/`, so nothing here touches AVFoundation,
//  Speech or the comparison service.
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
        makeSUT(script: Self.makeTestScript())
    }

    private func makeSUT(script: Script) -> SUT {
        let repository = MockScriptRepository(scriptToReturn: script)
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

        // The mock returns from `speak` immediately, so the VM moves on to
        // the user's line (and opens the mic) right after. Snapshot the mic
        // state at the moment the app speaks instead of after the fact.
        let ttsCalled = expectation(description: "TTS speak called")
        ttsCalled.assertForOverFulfill = false
        var listeningStartsWhenSpeaking: Int?
        sut.speaker.onSpeak = { [transcriber = sut.transcriber] _, _ in
            if listeningStartsWhenSpeaking == nil {
                listeningStartsWhenSpeaking = transcriber.startCallCount
            }
            ttsCalled.fulfill()
        }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "sancho")

        await fulfillment(of: [ttsCalled], timeout: 1.0)

        XCTAssertEqual(sut.speaker.spokenTexts.first, "Línea uno")
        XCTAssertEqual(sut.speaker.spokenLanguages.first, "es-ES")
        XCTAssertEqual(listeningStartsWhenSpeaking, 0,
                       "Audio listening must not start on an app turn")
    }

    /// User says line one, semantic service returns 0.85 (>= 0.80 threshold).
    /// VM must stop the mic and advance — confirmed because line two belongs
    /// to the app and we observe the TTS being asked to speak it.
    func test_userTurn_highSimilarity_advancesLine() async {
        let sut = makeSUT()
        sut.semantic.similarityToReturn = 0.85

        // After line two is spoken the VM listens again for line three, so
        // `onStart` fires twice; only the first one matters here.
        let listeningStarted = expectation(description: "Audio listening started")
        listeningStarted.assertForOverFulfill = false
        sut.transcriber.onStart = { _ in listeningStarted.fulfill() }

        // Snapshot state when line two is spoken: the mock returns at once,
        // so the VM immediately moves on to line three afterwards.
        var lineWhenSpeaking: String?
        var micStopsWhenSpeaking: Int?
        let nextLineSpoken = expectation(description: "App speaks line two")
        sut.speaker.onSpeak = { [viewModel = sut.viewModel, transcriber = sut.transcriber] text, _ in
            if text == "Línea dos" {
                lineWhenSpeaking = viewModel.currentLine?.id
                micStopsWhenSpeaking = transcriber.stopCallCount
                nextLineSpoken.fulfill()
            }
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
        XCTAssertEqual(micStopsWhenSpeaking, 1,
                       "VM must stop the mic before advancing")
        XCTAssertEqual(lineWhenSpeaking, "l2")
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

    // MARK: - Catalog refresh (T0)

    /// When the repository reports a change made elsewhere (an import, iCloud
    /// later), the catalog reloads without the user leaving the screen.
    func test_repositoryChange_reloadsCatalog() async {
        let sut = makeSUT()
        await sut.viewModel.loadCatalog()
        XCTAssertEqual(sut.repository.availableScriptsCallCount, 1)

        sut.repository.emitChange()

        await waitFor("catalog reloaded") { sut.repository.availableScriptsCallCount == 2 }
    }

    // MARK: - Skip while the app speaks (T22)

    /// While the app is speaking line one, "Saltar" must cut the speech off
    /// and move straight to the user's line (open the mic for line two).
    func test_skipWhileAppSpeaking_stopsSpeechAndStartsUserLine() async {
        let sut = makeSUT()
        sut.speaker.holdsUntilStopped = true

        let speaking = expectation(description: "App starts speaking line one")
        sut.speaker.onSpeak = { _, _ in speaking.fulfill() }
        let listeningStarted = expectation(description: "Mic opens for line two")
        sut.transcriber.onStart = { _ in listeningStarted.fulfill() }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "sancho")
        await fulfillment(of: [speaking], timeout: 1.0)
        XCTAssertEqual(sut.viewModel.phase, .appSpeaking)

        sut.viewModel.skipCurrentLine()
        await fulfillment(of: [listeningStarted], timeout: 1.0)

        XCTAssertEqual(sut.speaker.cancelledTexts, ["Línea uno"],
                       "Speech must be cut off when skipping")
        XCTAssertEqual(sut.viewModel.currentLine?.id, "l2")
        XCTAssertEqual(sut.viewModel.phase, .listening)
    }

    /// Skipping into another app line must speak that line and leave it
    /// running: the stop issued by the skip must not land on the new line.
    func test_skipWhileAppSpeaking_intoAnotherAppLine_keepsNextLineSpeaking() async {
        let script = Script(
            id: "test-script",
            title: "Two app lines in a row",
            language: "es-ES",
            roles: [
                Role(id: "quijote", name: "Don Quijote"),
                Role(id: "sancho", name: "Sancho Panza"),
                Role(id: "dulcinea", name: "Dulcinea")
            ],
            lines: [
                ScriptLine(id: "a1", roleId: "sancho", text: "Primera del sistema", order: 0),
                ScriptLine(id: "a2", roleId: "dulcinea", text: "Segunda del sistema", order: 1),
                ScriptLine(id: "u1", roleId: "quijote", text: "Línea del usuario", order: 2)
            ],
            userRoleId: "quijote"
        )
        let sut = makeSUT(script: script)
        sut.speaker.holdsUntilStopped = true

        let firstSpoken = expectation(description: "App speaks line a1")
        let secondSpoken = expectation(description: "App speaks line a2")
        sut.speaker.onSpeak = { text, _ in
            if text == "Primera del sistema" { firstSpoken.fulfill() }
            if text == "Segunda del sistema" { secondSpoken.fulfill() }
        }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [firstSpoken], timeout: 1.0)

        sut.viewModel.skipCurrentLine()
        await fulfillment(of: [secondSpoken], timeout: 1.0)

        // Give any stray stop a chance to run before asserting.
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(sut.speaker.cancelledTexts, ["Primera del sistema"],
                       "Only the skipped line may be cut off")
        XCTAssertEqual(sut.viewModel.currentLine?.id, "a2")
        XCTAssertEqual(sut.viewModel.phase, .appSpeaking)
        XCTAssertEqual(sut.transcriber.startCallCount, 0)
    }

    /// Two quick taps on "Saltar" before the first stop completes must skip
    /// one line, not two.
    func test_skipTwiceQuickly_skipsSingleLine() async {
        let sut = makeSUT()
        sut.speaker.holdsUntilStopped = true

        let speaking = expectation(description: "App starts speaking line one")
        sut.speaker.onSpeak = { _, _ in speaking.fulfill() }
        let listeningStarted = expectation(description: "Mic opens for line two")
        sut.transcriber.onStart = { _ in listeningStarted.fulfill() }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "sancho")
        await fulfillment(of: [speaking], timeout: 1.0)

        sut.viewModel.skipCurrentLine()
        sut.viewModel.skipCurrentLine()
        await fulfillment(of: [listeningStarted], timeout: 1.0)
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(sut.viewModel.currentLine?.id, "l2")
        XCTAssertEqual(sut.transcriber.startCallCount, 1)
    }

    // MARK: - Jump to my next line (T23)

    /// a1 a2 a3 a4 u1 a5 — the user plays "quijote" and speaks only u1.
    private static func makeSmallRoleScript() -> Script {
        Script(
            id: "test-script",
            title: "Small role",
            language: "es-ES",
            roles: [
                Role(id: "quijote", name: "Don Quijote"),
                Role(id: "sancho", name: "Sancho Panza")
            ],
            lines: [
                ScriptLine(id: "a1", roleId: "sancho", text: "Uno", order: 0),
                ScriptLine(id: "a2", roleId: "sancho", text: "Dos", order: 1),
                ScriptLine(id: "a3", roleId: "sancho", text: "Tres", order: 2),
                ScriptLine(id: "a4", roleId: "sancho", text: "Cuatro, tu pie", order: 3),
                ScriptLine(id: "u1", roleId: "quijote", text: "Mi línea", order: 4),
                ScriptLine(id: "a5", roleId: "sancho", text: "Cinco", order: 5)
            ],
            userRoleId: "quijote"
        )
    }

    /// The jump cuts off the current line, plays the cue, then opens the mic
    /// for the user's line. The lines in between are never spoken.
    func test_jumpToNextUserLine_playsCueThenListens() async {
        let sut = makeSUT(script: Self.makeSmallRoleScript())
        sut.speaker.holdsUntilStopped = true

        let firstSpoken = expectation(description: "App speaks a1")
        let cueSpoken = expectation(description: "App speaks the cue a4")
        sut.speaker.onSpeak = { text, _ in
            if text == "Uno" { firstSpoken.fulfill() }
            if text == "Cuatro, tu pie" { cueSpoken.fulfill() }
        }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [firstSpoken], timeout: 1.0)

        guard case .cue = sut.viewModel.nextUserLineJump else {
            return XCTFail("The jump must be offered on a1")
        }
        sut.viewModel.jumpToNextUserLine()
        await fulfillment(of: [cueSpoken], timeout: 1.0)

        XCTAssertEqual(sut.speaker.spokenTexts, ["Uno", "Cuatro, tu pie"])
        XCTAssertEqual(sut.speaker.cancelledTexts, ["Uno"])
        XCTAssertEqual(sut.viewModel.currentLine?.id, "a4")
        XCTAssertEqual(sut.viewModel.jumpedLineIDs, ["a1", "a2", "a3"])
        XCTAssertNil(sut.viewModel.nextUserLineJump,
                     "On the cue there's nothing left to jump")
        XCTAssertEqual(sut.transcriber.startCallCount, 0,
                       "The mic opens only after the cue has been heard")
    }

    /// With speech that finishes on its own, the jump plays the cue and
    /// then opens the mic for the user's line.
    func test_jumpToNextUserLine_thenUserTurn() async {
        let sut = makeSUT(script: Self.makeSmallRoleScript())
        sut.speaker.holdsUntilStopped = true

        let firstSpoken = expectation(description: "App speaks a1")
        sut.speaker.onSpeak = { text, _ in if text == "Uno" { firstSpoken.fulfill() } }
        let listening = expectation(description: "Mic opens for u1")
        sut.transcriber.onStart = { _ in listening.fulfill() }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [firstSpoken], timeout: 1.0)
        // a1 stays pending until the jump stops it; from the cue on,
        // utterances end by themselves.
        sut.speaker.holdsUntilStopped = false

        sut.viewModel.jumpToNextUserLine()
        await fulfillment(of: [listening], timeout: 1.0)

        XCTAssertEqual(sut.viewModel.currentLine?.id, "u1")
        XCTAssertEqual(sut.viewModel.phase, .listening)
        XCTAssertEqual(sut.speaker.spokenTexts, ["Uno", "Cuatro, tu pie"])
    }

    /// When the user has no lines left, the jump finishes the rehearsal and
    /// marks every remaining line as jumped, not failed.
    func test_jumpToNextUserLine_noUserLinesLeft_finishes() async {
        let script = Script(
            id: "test-script",
            title: "Ends with others",
            language: "es-ES",
            roles: [
                Role(id: "quijote", name: "Don Quijote"),
                Role(id: "sancho", name: "Sancho Panza")
            ],
            lines: [
                ScriptLine(id: "u1", roleId: "quijote", text: "Mi línea", order: 0),
                ScriptLine(id: "a1", roleId: "sancho", text: "Uno", order: 1),
                ScriptLine(id: "a2", roleId: "sancho", text: "Dos", order: 2)
            ],
            userRoleId: "quijote"
        )
        let sut = makeSUT(script: script)
        sut.semantic.similarityToReturn = 1.0
        sut.speaker.holdsUntilStopped = true

        let listening = expectation(description: "Mic opens for u1")
        sut.transcriber.onStart = { _ in listening.fulfill() }
        let a1Spoken = expectation(description: "App speaks a1")
        sut.speaker.onSpeak = { text, _ in if text == "Uno" { a1Spoken.fulfill() } }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [listening], timeout: 1.0)
        XCTAssertNil(sut.viewModel.nextUserLineJump, "No jump on the user's own line")

        sut.transcriber.emit(text: "Mi línea", isFinal: true)
        await fulfillment(of: [a1Spoken], timeout: 1.0)

        XCTAssertEqual(sut.viewModel.nextUserLineJump, .end(skipped: Array(script.orderedLines[1...])))
        sut.viewModel.jumpToNextUserLine()

        await waitFor("rehearsal finished") { sut.viewModel.phase == .finished }
        XCTAssertNil(sut.viewModel.currentLine)
        XCTAssertEqual(sut.viewModel.jumpedLineIDs, ["a1", "a2"])
        XCTAssertEqual(sut.speaker.spokenTexts, ["Uno"], "a2 must never be spoken")
    }

    /// Two quick taps jump once: the second tap computes the same target.
    func test_jumpTwiceQuickly_jumpsOnce() async {
        let sut = makeSUT(script: Self.makeSmallRoleScript())
        sut.speaker.holdsUntilStopped = true

        let firstSpoken = expectation(description: "App speaks a1")
        let cueSpoken = expectation(description: "App speaks the cue a4")
        sut.speaker.onSpeak = { text, _ in
            if text == "Uno" { firstSpoken.fulfill() }
            if text == "Cuatro, tu pie" { cueSpoken.fulfill() }
        }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await fulfillment(of: [firstSpoken], timeout: 1.0)

        sut.viewModel.jumpToNextUserLine()
        sut.viewModel.jumpToNextUserLine()
        await fulfillment(of: [cueSpoken], timeout: 1.0)
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(sut.viewModel.currentLine?.id, "a4")
        XCTAssertEqual(sut.viewModel.phase, .appSpeaking)
        XCTAssertEqual(sut.speaker.spokenTexts, ["Uno", "Cuatro, tu pie"])
    }

    /// Restarting clears the jumped lines from the previous run.
    func test_restart_clearsJumpedLines() async {
        let sut = makeSUT(script: Self.makeSmallRoleScript())
        sut.speaker.holdsUntilStopped = true

        let cueSpoken = expectation(description: "App speaks the cue a4")
        sut.speaker.onSpeak = { text, _ in if text == "Cuatro, tu pie" { cueSpoken.fulfill() } }

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await waitFor("speaking a1") { sut.viewModel.phase == .appSpeaking }
        sut.viewModel.jumpToNextUserLine()
        await fulfillment(of: [cueSpoken], timeout: 1.0)
        XCTAssertFalse(sut.viewModel.jumpedLineIDs.isEmpty)

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        XCTAssertTrue(sut.viewModel.jumpedLineIDs.isEmpty)
    }

    // MARK: - Failures (R11)

    private func failure(of viewModel: RehearsalViewModel) -> RehearsalFailure? {
        if case let .failed(failure) = viewModel.phase { return failure }
        return nil
    }

    func test_microphoneDenied_explainsAndOffersSettings() async {
        let sut = makeSUT()
        sut.transcriber.permissionsErrorToThrow = AudioTranscriptionError.microphonePermissionDenied

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await waitFor("failed phase") { self.failure(of: sut.viewModel) != nil }

        let failure = failure(of: sut.viewModel)
        XCTAssertEqual(failure?.kind, .microphoneDenied)
        XCTAssertEqual(failure?.recovery, .openSettings)
        XCTAssertEqual(sut.transcriber.startCallCount, 0, "The mic must not open without permission")
        XCTAssertEqual(sut.viewModel.currentLine?.id, "l1", "The session stays on the user's line")
    }

    func test_speechRecognitionDenied_offersSettings() async {
        let sut = makeSUT()
        sut.transcriber.permissionsErrorToThrow = AudioTranscriptionError.speechRecognitionPermissionDenied

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await waitFor("failed phase") { self.failure(of: sut.viewModel) != nil }

        XCTAssertEqual(failure(of: sut.viewModel)?.kind, .speechRecognitionDenied)
        XCTAssertEqual(failure(of: sut.viewModel)?.recovery, .openSettings)
    }

    func test_retryAfterGrantingPermission_listensAgain() async {
        let sut = makeSUT()
        sut.transcriber.permissionsErrorToThrow = AudioTranscriptionError.microphonePermissionDenied
        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await waitFor("failed phase") { self.failure(of: sut.viewModel) != nil }

        sut.transcriber.permissionsErrorToThrow = nil
        let listening = expectation(description: "Listening after retry")
        sut.transcriber.onStart = { _ in listening.fulfill() }
        sut.viewModel.retryAfterFailure()

        await fulfillment(of: [listening], timeout: 1.0)
        XCTAssertEqual(sut.viewModel.phase, .listening)
        XCTAssertEqual(sut.viewModel.currentLine?.id, "l1")
    }

    func test_noOnDeviceRecognition_namesTheLanguageAndOffersRetry() async {
        let sut = makeSUT()
        sut.transcriber.startErrorToThrow = AudioTranscriptionError.onDeviceUnavailable

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "quijote")
        await waitFor("failed phase") { self.failure(of: sut.viewModel) != nil }

        let failure = failure(of: sut.viewModel)
        XCTAssertEqual(failure?.kind, .recognitionLanguageUnavailable(language: "es-ES"))
        XCTAssertEqual(failure?.recovery, .retry)
    }

    func test_missingVoice_reportsVoiceUnavailable() async {
        let sut = makeSUT()
        sut.speaker.errorToThrow = TextToSpeechError.unsupportedLanguage("es-ES")

        sut.viewModel.startRehearsal(scriptId: "test-script", as: "sancho")
        await waitFor("failed phase") { self.failure(of: sut.viewModel) != nil }

        XCTAssertEqual(failure(of: sut.viewModel)?.kind, .voiceUnavailable(language: "es-ES"))
    }

    func test_retryAfterFailure_outsideAFailure_doesNothing() async {
        let sut = makeSUT()
        sut.viewModel.retryAfterFailure()
        XCTAssertEqual(sut.viewModel.phase, .idle)
        XCTAssertEqual(sut.transcriber.startCallCount, 0)
        XCTAssertEqual(sut.speaker.speakCallCount, 0)
    }
}
