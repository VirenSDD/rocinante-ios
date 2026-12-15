//
//  FailureCard.swift
//  rocinante
//
//  Explains a `RehearsalFailure` in plain Spanish (R11): an icon, a title,
//  what to do about it and, folded away, the technical detail for bug
//  reports. The buttons that fix the problem live with the caller.
//

import SwiftUI

struct FailureCard: View {

    let failure: RehearsalFailure

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(failure.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .symbolRenderingMode(.hierarchical)
            }
            .accessibilityAddTraits(.isHeader)

            Text(failure.message)
                .font(.callout)
                .foregroundStyle(Color(.secondaryText))
                .fixedSize(horizontal: false, vertical: true)

            if let detail = failure.detail {
                DisclosureGroup("Detalle técnico") {
                    Text(detail)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                }
                .font(.footnote)
                .tint(Color(.secondaryText))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(tint.opacity(0.3), lineWidth: 1)
        )
    }

    private var icon: String {
        switch failure.kind {
        case .microphoneDenied:                return "mic.slash.fill"
        case .speechRecognitionDenied,
             .recognitionLanguageUnavailable,
             .recognizerUnavailable:           return "waveform.slash"
        case .voiceUnavailable:                return "speaker.slash.fill"
        default:                               return "exclamationmark.triangle.fill"
        }
    }

    /// Permissions and missing languages are device settings, not
    /// errors: orange. Real failures: red.
    private var tint: Color {
        switch failure.kind {
        case .microphoneDenied, .speechRecognitionDenied,
             .recognitionLanguageUnavailable, .recognizerUnavailable,
             .voiceUnavailable:
            return .orange
        case .audioFailure, .loadFailed, .deleteFailed, .roleNotFound:
            return .red
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        FailureCard(failure: RehearsalFailure(.microphoneDenied))
        FailureCard(failure: RehearsalFailure(.recognitionLanguageUnavailable(language: "es-ES"),
                                              detail: "onDeviceUnavailable"))
    }
    .padding()
}
