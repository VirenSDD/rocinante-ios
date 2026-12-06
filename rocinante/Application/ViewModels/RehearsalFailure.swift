//
//  RehearsalFailure.swift
//  rocinante
//
//  What went wrong, told in the user's terms (R11). Each failure carries a
//  Spanish title and explanation, the action that can fix it (open Settings,
//  try again) and, separately, the technical detail for bug reports.
//  Review guidelines 2.1 and 5.1.1: denied permissions and missing
//  languages must be explained, never shown as raw errors or crashes.
//

import Foundation

public nonisolated struct RehearsalFailure: Equatable, Sendable {

    public enum Kind: Equatable, Sendable {
        /// The user denied microphone access.
        case microphoneDenied
        /// The user denied (or a profile restricts) speech recognition.
        case speechRecognitionDenied
        /// No on-device speech recognition for the script's language.
        case recognitionLanguageUnavailable(language: String)
        /// The recognizer exists but can't be used right now.
        case recognizerUnavailable
        /// No text-to-speech voice for the script's language.
        case voiceUnavailable(language: String)
        /// Microphone, speaker or line matching failed mid-rehearsal.
        case audioFailure
        /// The catalog or a script couldn't be read.
        case loadFailed
        /// A script couldn't be deleted.
        case deleteFailed
        /// The chosen character is no longer in the script.
        case roleNotFound
    }

    public enum Recovery: Equatable, Sendable {
        /// The fix is in the Settings app (permissions).
        case openSettings
        /// The problem may be gone on a second attempt.
        case retry
        /// Nothing to do on this screen except go back.
        case none
    }

    public let kind: Kind
    /// Technical description for bug reports; never the main message.
    public let detail: String?

    public init(_ kind: Kind, detail: String? = nil) {
        self.kind = kind
        self.detail = detail
    }

    public var title: String {
        switch kind {
        case .microphoneDenied:               return "Rocinante necesita el micrófono"
        case .speechRecognitionDenied:        return "Activa el reconocimiento de voz"
        case .recognitionLanguageUnavailable: return "Idioma no disponible sin conexión"
        case .recognizerUnavailable:          return "El reconocimiento de voz no está listo"
        case .voiceUnavailable:               return "No hay voz para este idioma"
        case .audioFailure:                   return "Algo ha fallado con el audio"
        case .loadFailed:                     return "No se ha podido abrir el guion"
        case .deleteFailed:                   return "No se ha podido borrar el guion"
        case .roleNotFound:                   return "Este personaje ya no está en el guion"
        }
    }

    public var message: String {
        switch kind {
        case .microphoneDenied:
            return "Para escuchar tus líneas, permite el acceso al micrófono en Ajustes. El audio no sale de tu dispositivo."
        case .speechRecognitionDenied:
            return "Rocinante comprueba tus líneas con el reconocimiento de voz del propio dispositivo; nada se envía a internet. Permítelo en Ajustes."
        case let .recognitionLanguageUnavailable(language):
            return "Este dispositivo no puede reconocer \(Self.displayName(of: language)) sin conexión. Comprueba que Dictado está activado para ese idioma en Ajustes > General > Teclado y vuelve a intentarlo."
        case .recognizerUnavailable:
            return "Puede que se esté preparando o que Dictado esté desactivado. Espera un momento y vuelve a intentarlo."
        case let .voiceUnavailable(language):
            return "Descarga una voz en \(Self.displayName(of: language)) en Ajustes > Accesibilidad > Contenido leído > Voces y vuelve a intentarlo."
        case .audioFailure:
            return "Vuelve a intentarlo. Si sigue pasando, cierra otras apps que estén usando el micrófono o el altavoz."
        case .loadFailed:
            return "Vuelve al catálogo e inténtalo de nuevo."
        case .deleteFailed:
            return "Inténtalo de nuevo más tarde."
        case .roleNotFound:
            return "Vuelve al catálogo y elige otro personaje."
        }
    }

    public var recovery: Recovery {
        switch kind {
        case .microphoneDenied, .speechRecognitionDenied:
            return .openSettings
        case .recognitionLanguageUnavailable, .recognizerUnavailable,
             .voiceUnavailable, .audioFailure:
            return .retry
        case .loadFailed, .deleteFailed, .roleNotFound:
            return .none
        }
    }

    // MARK: - Mapping service errors

    /// Maps an error from listening (permissions or recognition).
    public static func listening(_ error: Error, language: String) -> RehearsalFailure {
        switch error as? AudioTranscriptionError {
        case .microphonePermissionDenied:
            return RehearsalFailure(.microphoneDenied)
        case .speechRecognitionPermissionDenied:
            return RehearsalFailure(.speechRecognitionDenied)
        case .unsupportedLanguage, .onDeviceUnavailable:
            return RehearsalFailure(.recognitionLanguageUnavailable(language: language),
                                    detail: String(describing: error))
        case .recognizerUnavailable:
            return RehearsalFailure(.recognizerUnavailable)
        default:
            return RehearsalFailure(.audioFailure, detail: String(describing: error))
        }
    }

    /// Maps an error from speaking a line.
    public static func speaking(_ error: Error, language: String) -> RehearsalFailure {
        if case .unsupportedLanguage = error as? TextToSpeechError {
            return RehearsalFailure(.voiceUnavailable(language: language),
                                    detail: String(describing: error))
        }
        return RehearsalFailure(.audioFailure, detail: String(describing: error))
    }

    /// "es-ES" → "español (España)", in Spanish (the app's language).
    static func displayName(of language: String) -> String {
        Locale(identifier: "es").localizedString(forIdentifier: language) ?? language
    }
}
