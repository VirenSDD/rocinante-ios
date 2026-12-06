//
//  RehearsalFailureTests.swift
//  rocinanteTests
//
//  Service errors become explanations with a way out (R11).
//

import XCTest
@testable import rocinante

final class RehearsalFailureTests: XCTestCase {

    private struct SomeError: Error {}

    func test_listeningErrors_mapToKinds() {
        let cases: [(Error, RehearsalFailure.Kind)] = [
            (AudioTranscriptionError.microphonePermissionDenied, .microphoneDenied),
            (AudioTranscriptionError.speechRecognitionPermissionDenied, .speechRecognitionDenied),
            (AudioTranscriptionError.onDeviceUnavailable, .recognitionLanguageUnavailable(language: "es-ES")),
            (AudioTranscriptionError.unsupportedLanguage("es-ES"), .recognitionLanguageUnavailable(language: "es-ES")),
            (AudioTranscriptionError.recognizerUnavailable, .recognizerUnavailable),
            (AudioTranscriptionError.audioEngineFailure(underlying: SomeError()), .audioFailure),
            (SomeError(), .audioFailure)
        ]
        for (error, kind) in cases {
            XCTAssertEqual(RehearsalFailure.listening(error, language: "es-ES").kind, kind, "\(error)")
        }
    }

    func test_speakingErrors_mapToKinds() {
        XCTAssertEqual(RehearsalFailure.speaking(TextToSpeechError.unsupportedLanguage("en-GB"), language: "en-GB").kind,
                       .voiceUnavailable(language: "en-GB"))
        XCTAssertEqual(RehearsalFailure.speaking(SomeError(), language: "es-ES").kind, .audioFailure)
    }

    func test_permissions_openSettings_andHideTechnicalDetail() {
        for kind in [RehearsalFailure.Kind.microphoneDenied, .speechRecognitionDenied] {
            let failure = RehearsalFailure.listening(
                kind == .microphoneDenied
                    ? AudioTranscriptionError.microphonePermissionDenied
                    : AudioTranscriptionError.speechRecognitionPermissionDenied,
                language: "es-ES")
            XCTAssertEqual(failure.recovery, .openSettings)
            XCTAssertNil(failure.detail, "A denied permission is not a bug: no technical detail")
            XCTAssertTrue(failure.message.contains("Ajustes"))
        }
    }

    func test_recovery_perKind() {
        XCTAssertEqual(RehearsalFailure(.recognizerUnavailable).recovery, .retry)
        XCTAssertEqual(RehearsalFailure(.audioFailure).recovery, .retry)
        XCTAssertEqual(RehearsalFailure(.loadFailed).recovery, .none)
        XCTAssertEqual(RehearsalFailure(.roleNotFound).recovery, .none)
    }

    func test_languageMessages_nameTheLanguageInSpanish() {
        let failure = RehearsalFailure(.recognitionLanguageUnavailable(language: "en-GB"))
        XCTAssertTrue(failure.message.contains("inglés"), failure.message)
    }

    func test_everyKind_hasSpanishTitleAndMessage() {
        let kinds: [RehearsalFailure.Kind] = [
            .microphoneDenied, .speechRecognitionDenied,
            .recognitionLanguageUnavailable(language: "es-ES"), .recognizerUnavailable,
            .voiceUnavailable(language: "es-ES"), .audioFailure, .loadFailed,
            .deleteFailed, .roleNotFound
        ]
        for kind in kinds {
            let failure = RehearsalFailure(kind)
            XCTAssertFalse(failure.title.isEmpty)
            XCTAssertFalse(failure.message.isEmpty)
            XCTAssertFalse(failure.message.localizedCaseInsensitiveContains("error"),
                           "Messages explain; they don't print errors: \(kind)")
        }
    }
}
