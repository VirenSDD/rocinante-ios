//
//  AudioTranscriptionService.swift
//  rocinante
//
//  Domain port for speech-to-text transcription. The infrastructure
//  implementation (on-device `SFSpeechRecognizer`) lives outside the domain.
//

import Foundation

public nonisolated struct TranscriptionResult: Sendable, Hashable {
    public let text: String
    public let isFinal: Bool

    public init(text: String, isFinal: Bool) {
        self.text = text
        self.isFinal = isFinal
    }
}

public enum AudioTranscriptionError: Error, Sendable {
    case microphonePermissionDenied
    case speechRecognitionPermissionDenied
    case recognizerUnavailable
    case unsupportedLanguage(String)
    case onDeviceUnavailable
    case audioEngineFailure(underlying: Error)
    case cancelled
}

public protocol AudioTranscriptionService: Sendable {
    /// Requests microphone and speech-recognition permissions.
    /// Throws the corresponding error if the user denies them.
    func requestPermissions() async throws

    /// Starts a live transcription session.
    /// The stream emits partial `TranscriptionResult`s and a single one with
    /// `isFinal == true` when `stop()` is called or the recognizer ends the session.
    /// IMPORTANT: implementations must force `requiresOnDeviceRecognition = true`.
    func startTranscription(language: String) async throws -> AsyncThrowingStream<TranscriptionResult, Error>

    /// Stops audio capture and closes the active stream.
    func stop() async
}
