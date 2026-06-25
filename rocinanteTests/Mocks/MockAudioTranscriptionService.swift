//
//  MockAudioTranscriptionService.swift
//  rocinanteTests
//
//  In-memory test double for `AudioTranscriptionService`. Lets the test
//  drive the transcription stream manually via `emit(...)` / `emitError(...)`.
//

import Foundation
@testable import rocinante

final class MockAudioTranscriptionService: AudioTranscriptionService, @unchecked Sendable {

    // MARK: - Configuration

    /// Error thrown by `requestPermissions()`, or `nil` to grant.
    var permissionsErrorToThrow: Error?
    /// Error thrown by `startTranscription(language:)`, or `nil` to succeed.
    var startErrorToThrow: Error?

    // MARK: - Recorded calls

    private(set) var requestPermissionsCallCount = 0
    private(set) var startCallCount = 0
    private(set) var stopCallCount = 0
    private(set) var receivedLanguages: [String] = []

    // MARK: - Test hooks

    /// Called synchronously inside `startTranscription` so tests can fulfill
    /// expectations the moment the listening session opens.
    var onStart: ((String) -> Void)?

    // MARK: - Internal state

    private var continuation: AsyncThrowingStream<TranscriptionResult, Error>.Continuation?

    // MARK: - AudioTranscriptionService

    func requestPermissions() async throws {
        requestPermissionsCallCount += 1
        if let permissionsErrorToThrow { throw permissionsErrorToThrow }
    }

    func startTranscription(language: String) async throws -> AsyncThrowingStream<TranscriptionResult, Error> {
        startCallCount += 1
        receivedLanguages.append(language)
        onStart?(language)
        if let startErrorToThrow { throw startErrorToThrow }

        let (stream, continuation) = AsyncThrowingStream<TranscriptionResult, Error>.makeStream()
        self.continuation = continuation
        return stream
    }

    func stop() async {
        stopCallCount += 1
        continuation?.finish()
        continuation = nil
    }

    // MARK: - Driving the stream from tests

    /// Emits a partial or final transcription on the active stream.
    func emit(text: String, isFinal: Bool) {
        continuation?.yield(TranscriptionResult(text: text, isFinal: isFinal))
        if isFinal {
            continuation?.finish()
            continuation = nil
        }
    }

    /// Finishes the active stream with an error.
    func emitError(_ error: Error) {
        continuation?.finish(throwing: error)
        continuation = nil
    }
}
