//
//  UITestSupport.swift
//  rocinante
//
//  Debug-only wiring for UI tests (R12, T19). Launched with `-uiTesting`,
//  the app keeps its scripts in memory and swaps the voice and the
//  microphone for scripted stand-ins, so tests need no permissions, no
//  sound and no waiting. Not compiled into release builds.
//
//  Environment:
//    UITEST_TRANSCRIPT  what the "microphone" hears on the user's lines.
//                       Nothing is heard when missing.
//    UITEST_MIC_DENIED  "1" makes the microphone permission fail.
//    UITEST_DARK        "1" forces the dark appearance.
//

#if DEBUG

import SwiftUI

enum UITestSupport {

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains("-uiTesting")
    }

    static var colorScheme: ColorScheme? {
        isActive && ProcessInfo.processInfo.environment["UITEST_DARK"] == "1" ? .dark : nil
    }

    static func makeTranscriber() -> AudioTranscriptionService {
        let environment = ProcessInfo.processInfo.environment
        return ScriptedTranscriptionService(
            transcript: environment["UITEST_TRANSCRIPT"],
            microphoneDenied: environment["UITEST_MIC_DENIED"] == "1"
        )
    }

    static func makeSpeaker() -> TextToSpeechService {
        HeldSpeechService()
    }
}

/// "Speaks" each line until it is skipped, so a test can inspect the screen
/// for as long as it needs.
private struct HeldSpeechService: TextToSpeechService {

    func speak(text: String, language: String) async throws {
        try await Task.sleep(for: .seconds(3600))
    }

    func stop() async {}
}

/// Hears the same words on every user line and keeps listening until the
/// user taps "He terminado" or skips.
private struct ScriptedTranscriptionService: AudioTranscriptionService {

    let transcript: String?
    let microphoneDenied: Bool

    func requestPermissions() async throws {
        if microphoneDenied { throw AudioTranscriptionError.microphonePermissionDenied }
    }

    func startTranscription(language: String) async throws -> AsyncThrowingStream<TranscriptionResult, Error> {
        let (stream, continuation) = AsyncThrowingStream<TranscriptionResult, Error>.makeStream()
        if let transcript {
            continuation.yield(TranscriptionResult(text: transcript, isFinal: false))
        }
        // Left open on purpose: the stream ends when the rehearsal cancels it.
        held.append(continuation)
        return stream
    }

    func stop() async {}
}

/// Keeps open streams alive; dropping a continuation would finish them.
private var held: [AsyncThrowingStream<TranscriptionResult, Error>.Continuation] = []

#endif
