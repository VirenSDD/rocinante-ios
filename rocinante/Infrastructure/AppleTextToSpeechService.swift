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
    /// The utterance `continuation` is waiting on. Delegate callbacks for any
    /// other utterance are ignored: after `stopSpeaking(at:)`, `didCancel`
    /// for the old utterance can arrive *after* the next `speak` has started,
    /// and must not resolve the new one (that left skips stuck — T22).
    private var pendingUtterance: AVSpeechUtterance?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - TextToSpeechService

    public func speak(text: String, language: String) async throws {
        guard let voice = AVSpeechSynthesisVoice(language: language) else {
            throw TextToSpeechError.unsupportedLanguage(language)
        }

        // Configure the session as `.playAndRecord` with `.defaultToSpeaker`
        // so both TTS output and mic input can share the same session
        // without renegotiating hardware routing between phases. This
        // shaves ~100-200ms off the perceived "app starts speaking" delay
        // that used to happen every time we switched from `.record` back
        // to `.playback`. `setCategory` is idempotent when the config
        // matches, so calling it repeatedly is cheap.
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .spokenAudio,
                options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true)
        } catch {
            // Non-fatal: continue and let the synthesizer try. Worst case the
            // audio just won't be audible — caller already gets `.cancelled`
            // / `.synthesisFailed` semantics if anything else breaks.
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
                pendingUtterance = utterance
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
        resume(throwing: nil, for: utterance)
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        resume(throwing: TextToSpeechError.cancelled, for: utterance)
    }

    // MARK: - Private

    private func stopSpeakingNow() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    /// Resolves the pending `speak` call. With `utterance`, only if that is
    /// the utterance being waited on; without, whatever is pending.
    private func resume(throwing error: Error?, for utterance: AVSpeechUtterance? = nil) {
        lock.lock()
        if let utterance, utterance !== pendingUtterance {
            lock.unlock()
            return
        }
        let pending = continuation
        continuation = nil
        pendingUtterance = nil
        lock.unlock()

        guard let pending else { return }
        if let error {
            pending.resume(throwing: error)
        } else {
            pending.resume()
        }
    }
}
