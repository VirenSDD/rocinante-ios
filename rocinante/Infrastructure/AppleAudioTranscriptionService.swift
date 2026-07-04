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
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var continuation: AsyncThrowingStream<TranscriptionResult, Error>.Continuation?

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

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) else {
            throw AudioTranscriptionError.unsupportedLanguage(language)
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

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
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

        let task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { await self.handle(result: result, error: error) }
        }

        self.recognizer = recognizer
        self.request = request
        self.task = task
        self.continuation = continuation

        continuation.onTermination = { [weak self] _ in
            Task { [weak self] in await self?.teardown() }
        }

        return stream
    }

    public func stop() async {
        await teardown()
    }

    // MARK: - Private

    private func handle(result: SFSpeechRecognitionResult?, error: Error?) {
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
            continuation?.finish(throwing: AudioTranscriptionError.audioEngineFailure(underlying: error))
            cleanup()
        }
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
        // Release the audio session so the next consumer (e.g. TTS playback)
        // can switch the category to `.playback` without contention.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func cleanup() {
        silenceTask?.cancel()
        silenceTask = nil
        request = nil
        task = nil
        recognizer = nil
        continuation = nil
    }
}
