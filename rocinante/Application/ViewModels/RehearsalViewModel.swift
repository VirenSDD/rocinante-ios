//
//  RehearsalViewModel.swift
//  rocinante
//
//  Application-layer ViewModel that orchestrates a rehearsal session.
//  Pure dependency-inverted: receives the four protocols by initializer.
//  Acts as a state machine that drives the rehearsal flow:
//
//      idle → loading → ready
//                        │
//                        ▼
//          ┌──── processNextLine() ────┐
//          │                           │
//     appSpeaking                  listening
//          │                           │
//          ▼                           ▼
//       advance              validateUserSpeech
//          │                     │         │
//          │                  ≥ 0.80    < 0.80
//          │                     │         │
//          └──────────► advance  │     mismatch (waits for retry
//                                ▼         via processNextLine())
//                             finished
//

import Foundation
import Observation

@Observable
public final class RehearsalViewModel {

    // MARK: - State Machine

    public enum RehearsalPhase: Equatable, Sendable {
        case idle
        case loading
        case ready
        case appSpeaking
        case listening
        case validating
        case mismatch(similarity: Double, lastTranscript: String)
        case finished
        case failed(RehearsalFailure)
    }

    // MARK: - Tunables

    /// Cosine similarity threshold above which the user line is accepted.
    /// Lives here (application layer) because "what is close enough" is a
    /// rehearsal policy, not a property of the semantic service.
    public static let similarityThreshold: Double = 0.80

    // MARK: - Observed State

    public private(set) var phase: RehearsalPhase = .idle
    public private(set) var script: Script?
    public private(set) var currentLine: ScriptLine?
    public private(set) var liveTranscription: String = ""
    /// Catalog of scripts offered by the repository. Empty until `loadCatalog()`
    /// resolves. The UI shows the picker when `script == nil` and this is populated.
    public private(set) var availableScripts: [ScriptSummary] = []
    /// Lines passed over with "Ir a mi siguiente intervención" in this
    /// session. The UI shows them collapsed; they are neither attempts nor
    /// failures (T15 stats must ignore them).
    public private(set) var jumpedLineIDs: Set<String> = []

    /// Where "Ir a mi siguiente intervención" would land right now, or `nil`
    /// when the button shouldn't be offered (the current line is the user's,
    /// or it is already the user's cue).
    public var nextUserLineJump: Script.JumpTarget? {
        guard let script, let currentLine else { return nil }
        return script.jumpToNextUserLine(from: currentLine)
    }

    // MARK: - Dependencies (injected via protocols)

    private let scriptRepository: ScriptRepository
    private let transcriber: AudioTranscriptionService
    private let speaker: TextToSpeechService
    private let semanticComparator: SemanticComparisonService

    // MARK: - Internals

    private var currentTask: Task<Void, Never>?
    /// Refreshes the catalog whenever the repository reports a change.
    private var changesTask: Task<Void, Never>?

    // MARK: - Init

    public init(
        scriptRepository: ScriptRepository,
        transcriber: AudioTranscriptionService,
        speaker: TextToSpeechService,
        semanticComparator: SemanticComparisonService
    ) {
        self.scriptRepository = scriptRepository
        self.transcriber = transcriber
        self.speaker = speaker
        self.semanticComparator = semanticComparator
        observeRepositoryChanges()
    }

    deinit {
        changesTask?.cancel()
    }

    /// Keeps `availableScripts` current when scripts change outside the
    /// current screen (imports today, iCloud later).
    private func observeRepositoryChanges() {
        let changes = scriptRepository.changes()
        changesTask = Task { [weak self] in
            for await _ in changes {
                guard let self else { return }
                await self.loadCatalog()
            }
        }
    }

    // MARK: - Public API

    /// Loads the list of scripts offered by the repository into `availableScripts`.
    /// Typical entry point when the app first appears — the view calls this from
    /// its `.task { … }` modifier. Also used after save/delete to refresh.
    public func loadCatalog() async {
        do {
            availableScripts = try await scriptRepository.availableScripts()
        } catch {
            phase = .failed(RehearsalFailure(.loadFailed, detail: String(describing: error)))
        }
    }

    /// Loads the full aggregate for the given id — used by the catalog when
    /// the user asks to edit an existing script.
    public func loadScript(id: String) async -> Script? {
        do {
            return try await scriptRepository.loadScript(id: id)
        } catch {
            phase = .failed(RehearsalFailure(.loadFailed, detail: String(describing: error)))
            return nil
        }
    }

    /// Deletes a script from the repository and refreshes the catalog.
    public func deleteScript(id: String) async {
        do {
            try await scriptRepository.delete(id: id)
            await loadCatalog()
        } catch {
            phase = .failed(RehearsalFailure(.deleteFailed, detail: String(describing: error)))
        }
    }

    /// Exposes the repository so the editor view model can be constructed
    /// with the same instance without smuggling infrastructure through the UI.
    public var repository: ScriptRepository {
        scriptRepository
    }

    /// Loads the script identified by `scriptId` and starts the rehearsal with
    /// the user playing `userRoleId`. Atomic: picks script + role in one call so
    /// the UI can just wire two taps into it.
    public func startRehearsal(scriptId: String, as userRoleId: String) {
        cancelOngoingWork()
        phase = .loading
        liveTranscription = ""
        jumpedLineIDs = []

        currentTask = Task {
            do {
                // 1. Fetch the full aggregate from the repository.
                let loaded = try await scriptRepository.loadScript(id: scriptId)

                // 2. Validate the role exists in the script.
                guard loaded.roles.contains(where: { $0.id == userRoleId }) else {
                    phase = .failed(RehearsalFailure(.roleNotFound, detail: "Role '\(userRoleId)' not found in script \(scriptId)."))
                    return
                }

                // 3. Rebuild the aggregate so its `userRoleId` reflects who plays now.
                let scriptForSession = Script(
                    id: loaded.id,
                    title: loaded.title,
                    language: loaded.language,
                    roles: loaded.roles,
                    lines: loaded.lines,
                    userRoleId: userRoleId
                )
                self.script = scriptForSession
                self.currentLine = scriptForSession.orderedLines.first
                self.phase = .ready

                // 4. Kick off the loop.
                processNextLine()
            } catch {
                phase = .failed(RehearsalFailure(.loadFailed, detail: String(describing: error)))
            }
        }
    }

    /// Skips the current line and advances to the next, whatever state the
    /// session is in. Meant for edge cases the recognizer can't resolve
    /// (e.g. the "Mindanao vs. Mandanao" pun where two nearly-homophone
    /// words are essential to the line and STT can't tell them apart).
    /// Does NOT count as a successful attempt — it's an escape hatch.
    ///
    /// Also used while the app is speaking (T22). Speech and mic are stopped
    /// *before* advancing: a stop that lands after the next line has started
    /// would cut that line off and leave the session stuck in `.appSpeaking`.
    /// Repeated taps before the stop completes skip a single line.
    public func skipCurrentLine() {
        guard script != nil, currentLine != nil else { return }
        cancelOngoingWork()
        currentTask = Task { [speaker, transcriber] in
            await speaker.stop()
            await transcriber.stop()
            guard !Task.isCancelled else { return }
            advanceToNextLine()
        }
    }

    /// Clears the current session and returns to the catalog picker.
    /// Preserves `availableScripts` so the user doesn't wait for a re-fetch.
    public func returnToCatalog() {
        cancelOngoingWork()
        Task {
            await speaker.stop()
            await transcriber.stop()
        }
        script = nil
        currentLine = nil
        liveTranscription = ""
        jumpedLineIDs = []
        phase = .idle
    }

    /// Jumps to the line right before the user's next line, so they hear
    /// their cue and then speak (T23). With no user lines left, the
    /// rehearsal finishes. Stops speech and mic first, like `skipCurrentLine()`,
    /// and repeated taps before the stop completes jump once.
    public func jumpToNextUserLine() {
        guard let target = nextUserLineJump else { return }
        cancelOngoingWork()
        currentTask = Task { [speaker, transcriber] in
            await speaker.stop()
            await transcriber.stop()
            guard !Task.isCancelled else { return }
            switch target {
            case let .cue(cue, skipped):
                jumpedLineIDs.formUnion(skipped.map(\.id))
                currentLine = cue
                processNextLine()
            case let .end(skipped):
                jumpedLineIDs.formUnion(skipped.map(\.id))
                currentLine = nil
                phase = .finished
            }
        }
    }

    /// Decides what to do with the current line:
    ///   - app's line → speak it via TTS and auto-advance when finished.
    ///   - user's line → start listening and validate when transcription is final.
    /// If there is no current line the session is `.finished`.
    public func processNextLine() {
        guard let script, let line = currentLine else {
            phase = .finished
            return
        }

        if script.isUserLine(line) {
            startListening(for: line, in: script)
        } else {
            speakAppLine(line, in: script)
        }
    }

    /// Public hook to validate a transcription against the current line.
    /// Exposed so the UI (or tests) can feed transcriptions manually.
    /// In the normal flow, `startListening` invokes this internally when the
    /// transcription becomes final.
    public func validateUserSpeech(transcription: String) {
        guard let script, let line = currentLine else { return }
        cancelOngoingWork()
        phase = .validating

        currentTask = Task {
            await runValidation(transcription: transcription, line: line, script: script)
        }
    }

    /// Tries the current line again after a failure that offers `.retry` or
    /// `.openSettings` (R11): e.g. the user granted the microphone in
    /// Settings, downloaded a voice, or the recognizer became available.
    /// Does nothing when there is no line to go back to.
    public func retryAfterFailure() {
        guard case .failed = phase, script != nil, currentLine != nil else { return }
        processNextLine()
    }

    /// Aborts any ongoing speech / transcription and resets the phase to `.idle`.
    public func stop() {
        cancelOngoingWork()
        Task {
            await speaker.stop()
            await transcriber.stop()
        }
        phase = .idle
        liveTranscription = ""
    }

    // MARK: - State Machine Steps

    /// App's turn: speak the line, then advance.
    private func speakAppLine(_ line: ScriptLine, in script: Script) {
        phase = .appSpeaking
        liveTranscription = ""
        cancelOngoingWork()

        currentTask = Task {
            do {
                try await speaker.speak(text: line.text, language: script.language)
                advanceToNextLine()
            } catch is CancellationError {
                // The Task was cancelled (e.g. user called stop). Ignore.
            } catch TextToSpeechError.cancelled {
                // Same — explicit cancellation from the synthesizer.
            } catch {
                // An error from a line the user already skipped is not news.
                guard !Task.isCancelled else { return }
                phase = .failed(.speaking(error, language: script.language))
            }
        }
    }

    /// User's turn: open the mic, stream partial transcriptions, validate on final.
    private func startListening(for line: ScriptLine, in script: Script) {
        phase = .listening
        liveTranscription = ""
        cancelOngoingWork()

        currentTask = Task {
            var lastNonEmptyPartial = ""
            var shouldReopenForEmptyResult = false
            do {
                // 1. Ensure permissions (no-op if already granted).
                try await transcriber.requestPermissions()

                // 2. Open the recognition stream in the script's language.
                let stream = try await transcriber.startTranscription(language: script.language)

                // 3. Consume partials. Keep a copy of the last non-empty partial
                //    because the on-device recognizer sometimes emits its
                //    `isFinal` with an empty string after `endAudio()`, losing
                //    the last good transcript otherwise.
                for try await result in stream {
                    let trimmed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        lastNonEmptyPartial = trimmed
                        liveTranscription = result.text
                    }
                    if result.isFinal {
                        let textToValidate = trimmed.isEmpty ? lastNonEmptyPartial : trimmed
                        if textToValidate.isEmpty {
                            // Truly nothing was captured — re-open the mic.
                            shouldReopenForEmptyResult = true
                        } else {
                            liveTranscription = textToValidate
                            await runValidation(transcription: textToValidate, line: line, script: script)
                        }
                        break
                    }
                }
            } catch is CancellationError {
                // Cancelled — nothing to do.
            } catch {
                // After a skip/stop this task is cancelled; a late recognizer
                // error must not replace the next line's state with `.failed`.
                guard !Task.isCancelled else { return }
                phase = .failed(.listening(error, language: script.language))
                return
            }
            guard !Task.isCancelled else { return }
            if shouldReopenForEmptyResult {
                startListening(for: line, in: script)
            }
        }
    }

    /// Computes similarity and either advances or re-listens.
    /// Threshold check uses `Self.similarityThreshold` (0.80).
    private func runValidation(transcription: String, line: ScriptLine, script: Script) async {
        do {
            let similarity = try await semanticComparator.similarity(
                between: line.text,
                and: transcription,
                language: script.language
            )

            if similarity >= Self.similarityThreshold {
                // Accepted: stop the mic and move on.
                await transcriber.stop()
                advanceToNextLine()
            } else {
                // Not close enough: stop the mic and stay on the current line.
                // The UI surfaces the mismatch hint via `phase` and decides
                // when to retry by calling `processNextLine()` again (or `stop()`).
                await transcriber.stop()
                phase = .mismatch(similarity: similarity, lastTranscript: transcription)
            }
        } catch {
            phase = .failed(RehearsalFailure(.audioFailure, detail: String(describing: error)))
        }
    }

    /// Moves the cursor to the next line and re-enters the loop.
    /// Sets `.finished` when there are no more lines.
    private func advanceToNextLine() {
        guard let script, let line = currentLine else {
            phase = .finished
            return
        }
        if let next = script.nextLine(after: line) {
            currentLine = next
            processNextLine()
        } else {
            currentLine = nil
            phase = .finished
        }
    }

    private func cancelOngoingWork() {
        currentTask?.cancel()
        currentTask = nil
    }
}
