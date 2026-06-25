//
//  AppleTextToSpeechService.swift
//  rocinante
//
//  Concrete implementation of `TextToSpeechService` backed by `AVSpeechSynthesizer`.
//  Bridges the delegate-based completion into async/await via a `CheckedContinuation`,
//  and supports `Task.cancel()` through `withTaskCancellationHandler`.
//

import Foundation
import AVFoundation

public nonisolated final class AppleTextToSpeechService: NSObject, TextToSpeechService, AVSpeechSynthesizerDelegate, @unchecked Sendable {

    private let synthesizer = AVSpeechSynthesizer()
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Error>?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - TextToSpeechService

    public func speak(text: String, language: String) async throws {
        guard let voice = AVSpeechSynthesisVoice(language: language) else {
            throw TextToSpeechError.unsupportedLanguage(language)
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                // Replace any stale continuation (caller should not overlap calls,
                // but be defensive to avoid leaking a pending one).
                resume(throwing: TextToSpeechError.cancelled)
                lock.lock()
                continuation = cont
                lock.unlock()
                synthesizer.speak(utterance)
            }
        } onCancel: {
            stopSpeakingNow()
        }
    }

    public func stop() async {
        stopSpeakingNow()
    }

    // MARK: - AVSpeechSynthesizerDelegate

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        resume(throwing: nil)
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        resume(throwing: TextToSpeechError.cancelled)
    }

    // MARK: - Private

    private func stopSpeakingNow() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func resume(throwing error: Error?) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()

        guard let pending else { return }
        if let error {
            pending.resume(throwing: error)
        } else {
            pending.resume()
        }
    }
}
