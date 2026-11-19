//
//  AppleAudioTranscriptionService.swift
//  rocinante
//
//  Concrete implementation of `AudioTranscriptionService` backed by
//  `SFSpeechRecognizer` + `AVAudioEngine`. Forces on-device recognition
//  to keep audio data local and work offline.
//

import Foundation
import AVFoundation
import Speech

public actor AppleAudioTranscriptionService: AudioTranscriptionService {

    private let audioEngine = AVAudioEngine()
    /// Cached recognizer, keyed by BCP-47 language. `SFSpeechRecognizer`
    /// initialization is not free (~50ms on first call for a locale) and it
    /// carries model state internally — reusing it across sessions is a
    /// noticeable win in perceived responsiveness.
    private var recognizerCache: [String: SFSpeechRecognizer] = [:]
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var continuation: AsyncThrowingStream<TranscriptionResult, Error>.Continuation?
    /// Identifies the live recognition session. Recognizer callbacks and
    /// stream-termination cleanups carry the id of the session that created
    /// them and are ignored once that session is over: after `stop()` the
    /// recognizer still reports (e.g. "No speech detected") for the cancelled
    /// task, which used to surface as an error after skipping a line, or to
    /// tear down the *next* session.
    private var currentSession: UUID?

    /// Silence-detection task: each partial result reschedules it; if it
    /// fires (no new partials for `silenceTimeout`), the request is closed
    /// so the recognizer emits its final result. Required because on-device
    /// recognition does not auto-finalize on natural pauses.
    private var silenceTask: Task<Void, Never>?
    private let silenceTimeout: Duration = .milliseconds(1500)

    public init() {}

    // MARK: - Permissions

    public func requestPermissions() async throws {
        let speechStatus: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else {
            throw AudioTranscriptionError.speechRecognitionPermissionDenied
        }

        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else {
            throw AudioTranscriptionError.microphonePermissionDenied
        }
    }

    // MARK: - Transcription

    public func startTranscription(
        language: String
    ) async throws -> AsyncThrowingStream<TranscriptionResult, Error> {
        await teardown()

        let recognizer: SFSpeechRecognizer
        if let cached = recognizerCache[language] {
            recognizer = cached
        } else {
            guard let fresh = SFSpeechRecognizer(locale: Locale(identifier: language)) else {
                throw AudioTranscriptionError.unsupportedLanguage(language)
            }
            recognizerCache[language] = fresh
            recognizer = fresh
        }
        guard recognizer.isAvailable else {
            throw AudioTranscriptionError.recognizerUnavailable
        }
        guard recognizer.supportsOnDeviceRecognition else {
            throw AudioTranscriptionError.onDeviceUnavailable
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true

        // Use `.playAndRecord` so TTS output and mic input can share the
        // same active session — no hardware renegotiation between phases.
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .spokenAudio,
                options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true)
        } catch {
            throw AudioTranscriptionError.audioEngineFailure(underlying: error)
        }

        let inputNode = audioEngine.inputNode
        inputNode.removeTap(onBus: 0)
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        // The tap closure runs on an audio thread (not on the actor).
        // Capturing `request` by reference keeps it alive for the closure's lifetime.
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            throw AudioTranscriptionError.audioEngineFailure(underlying: error)
        }

        let (stream, continuation) = AsyncThrowingStream<TranscriptionResult, Error>.makeStream()
        let sessionID = UUID()
        currentSession = sessionID

        let task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { await self.handle(result: result, error: error, session: sessionID) }
        }

        self.request = request
        self.task = task
        self.continuation = continuation

        continuation.onTermination = { [weak self] _ in
            Task { [weak self] in await self?.teardown(ifCurrent: sessionID) }
        }

        return stream
    }

    public func stop() async {
        await teardown()
    }

    // MARK: - Private

    private func handle(result: SFSpeechRecognitionResult?, error: Error?, session: UUID) {
        guard session == currentSession else { return }
        if let result {
            let text = result.bestTranscription.formattedString
            continuation?.yield(
                TranscriptionResult(text: text, isFinal: result.isFinal)
            )
            if result.isFinal {
                continuation?.finish()
                cleanup()
            } else if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                // Only arm the silence countdown once we've heard real content.
                // Skipping empty partials avoids cutting the user off before
                // they start speaking (the recognizer often emits a few empty
                // partials while warming up).
                rescheduleSilenceTimer()
            }
        }
        if let error {
            if Self.isNoSpeechDetected(error) {
                // The user stayed silent: not a failure. Report an empty final
                // result so the rehearsal simply listens again.
                continuation?.yield(TranscriptionResult(text: "", isFinal: true))
                continuation?.finish()
            } else {
                continuation?.finish(throwing: AudioTranscriptionError.audioEngineFailure(underlying: error))
            }
            cleanup()
        }
    }

    /// `kAFAssistantErrorDomain` 1110: the recognizer heard no speech.
    nonisolated private static func isNoSpeechDetected(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == "kAFAssistantErrorDomain" && nsError.code == 1110
    }

    /// Tears down only if `session` is still the live one (used by stream
    /// termination, which can fire after a newer session has started).
    private func teardown(ifCurrent session: UUID) async {
        guard session == currentSession else { return }
        await teardown()
    }

    /// Resets the silence countdown. If no new partial arrives within
    /// `silenceTimeout`, the audio input is closed so the recognizer
    /// emits its final result and the stream completes.
    private func rescheduleSilenceTimer() {
        silenceTask?.cancel()
        silenceTask = Task { [weak self, silenceTimeout] in
            try? await Task.sleep(for: silenceTimeout)
            guard !Task.isCancelled else { return }
            await self?.closeAudioInputDueToSilence()
        }
    }

    private func closeAudioInputDueToSilence() {
        // `endAudio()` tells the recognizer there is no more input coming.
        // It will then deliver the buffered result with `isFinal = true`,
        // which `handle(result:error:)` forwards to the consumer.
        request?.endAudio()
    }

    private func teardown() async {
        currentSession = nil
        silenceTask?.cancel()
        silenceTask = nil
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        continuation?.finish()
        cleanup()
        // NOTE: intentionally NOT deactivating the audio session here.
        // Both TTS and STT share `.playAndRecord`, so leaving it active
        // avoids the ~100-200ms hardware renegotiation on the next phase.
    }

    private func cleanup() {
        silenceTask?.cancel()
        silenceTask = nil
        request = nil
        task = nil
        continuation = nil
        // NOTE: recognizerCache is intentionally preserved across sessions.
    }
}
