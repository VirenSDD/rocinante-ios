//
//  TextToSpeechService.swift
//  rocinante
//
//  Domain port for speech synthesis. The infrastructure layer provides
//  a concrete implementation (e.g. `AVSpeechSynthesizerService`).
//

import Foundation

public enum TextToSpeechError: Error, Sendable {
    case unsupportedLanguage(String)
    case synthesisFailed(underlying: Error)
    case cancelled
}

public protocol TextToSpeechService: Sendable {
    /// Synthesizes and plays `text` in the given BCP-47 `language` (e.g. "es-ES").
    /// Returns when playback finishes. Cancellable via `Task.cancel()`.
    func speak(text: String, language: String) async throws

    /// Immediately stops any ongoing speech.
    func stop() async
}
