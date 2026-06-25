//
//  MockTextToSpeechService.swift
//  rocinanteTests
//
//  In-memory test double for `TextToSpeechService`.
//

import Foundation
@testable import rocinante

final class MockTextToSpeechService: TextToSpeechService, @unchecked Sendable {

    // MARK: - Configuration

    /// Error thrown by `speak(...)`, or `nil` to succeed silently.
    var errorToThrow: Error?

    // MARK: - Recorded calls

    private(set) var speakCallCount = 0
    private(set) var stopCallCount = 0
    private(set) var spokenTexts: [String] = []
    private(set) var spokenLanguages: [String] = []

    // MARK: - Test hooks

    /// Invoked at the start of `speak(...)` so tests can fulfill expectations.
    var onSpeak: ((_ text: String, _ language: String) -> Void)?

    // MARK: - TextToSpeechService

    func speak(text: String, language: String) async throws {
        speakCallCount += 1
        spokenTexts.append(text)
        spokenLanguages.append(language)
        onSpeak?(text, language)
        if let errorToThrow { throw errorToThrow }
        // Returns immediately — simulates "speech finished".
    }

    func stop() async {
        stopCallCount += 1
    }
}
