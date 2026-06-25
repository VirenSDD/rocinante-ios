//
//  RehearsalView.swift
//  rocinante
//
//  Minimalist SwiftUI view that renders the rehearsal session.
//  Owns no domain logic — only reads `RehearsalViewModel` state and forwards
//  user intents back to it.
//

import SwiftUI

struct RehearsalView: View {

    let viewModel: RehearsalViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            phaseBadge
            lineCard
            Spacer()
            primaryAction
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemBackground))
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.script?.title ?? "Rocinante")
                .font(.title2)
                .fontWeight(.semibold)
            if let role = viewModel.script?.userRole {
                Text("Interpretas a \(role.name)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Phase badge

    private var phaseBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: phaseIcon)
                .symbolEffect(.pulse, options: .repeating, isActive: viewModel.phase == .listening)
                .foregroundStyle(phaseColor)
            Text(phaseLabel)
                .font(.callout)
                .fontWeight(.medium)
                .foregroundStyle(phaseColor)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(phaseColor.opacity(0.12), in: Capsule())
    }

    private var phaseIcon: String {
        switch viewModel.phase {
        case .idle, .ready:    return "theatermasks"
        case .loading:         return "hourglass"
        case .appSpeaking:     return "speaker.wave.2.fill"
        case .listening:       return "mic.fill"
        case .validating:      return "ellipsis"
        case .mismatch:        return "exclamationmark.triangle.fill"
        case .finished:        return "checkmark.seal.fill"
        case .failed:          return "xmark.octagon.fill"
        }
    }

    private var phaseLabel: String {
        switch viewModel.phase {
        case .idle:            return "Listo para empezar"
        case .loading:         return "Cargando guion…"
        case .ready:           return "Preparado"
        case .appSpeaking:     return "Hablando…"
        case .listening:       return "Te escucho"
        case .validating:      return "Comprobando…"
        case .mismatch:        return "No te he entendido"
        case .finished:        return "Ensayo completado"
        case .failed:          return "Error"
        }
    }

    private var phaseColor: Color {
        switch viewModel.phase {
        case .listening:        return .green
        case .appSpeaking:      return .blue
        case .validating:       return .orange
        case .mismatch, .failed: return .red
        case .finished:         return .green
        default:                return .secondary
        }
    }

    // MARK: - Line card

    @ViewBuilder private var lineCard: some View {
        if let line = viewModel.currentLine, let script = viewModel.script {
            VStack(alignment: .leading, spacing: 12) {
                Text(script.role(of: line)?.name ?? "—")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                Text(line.text)
                    .font(.title3)
                    .fontWeight(.regular)
                    .multilineTextAlignment(.leading)

                if viewModel.phase == .listening || viewModel.phase == .validating {
                    Divider().padding(.top, 4)
                    Text(viewModel.liveTranscription.isEmpty
                         ? "Empieza a hablar…"
                         : viewModel.liveTranscription)
                        .font(.body)
                        .italic()
                        .foregroundStyle(viewModel.liveTranscription.isEmpty ? .tertiary : .primary)
                }

                if case let .mismatch(similarity, transcript) = viewModel.phase {
                    Divider().padding(.top, 4)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Escuché: «\(transcript)»")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text("Similitud: \(String(format: "%.0f%%", similarity * 100))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        } else if case let .failed(message) = viewModel.phase {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }

    // MARK: - Primary action

    @ViewBuilder private var primaryAction: some View {
        switch viewModel.phase {
        case .idle, .ready, .finished, .failed:
            Button {
                viewModel.startRehearsal(as: "quijote")
            } label: {
                actionLabel(viewModel.phase == .finished ? "Ensayar de nuevo" : "Empezar ensayo",
                            icon: "play.fill")
            }
            .buttonStyle(.borderedProminent)

        case .mismatch:
            HStack(spacing: 12) {
                Button {
                    viewModel.processNextLine()
                } label: {
                    actionLabel("Reintentar", icon: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)

                Button(role: .destructive) {
                    viewModel.stop()
                } label: {
                    actionLabel("Salir", icon: "stop.fill")
                }
                .buttonStyle(.bordered)
            }

        case .appSpeaking, .listening, .validating, .loading:
            Button(role: .destructive) {
                viewModel.stop()
            } label: {
                actionLabel("Detener", icon: "stop.fill")
            }
            .buttonStyle(.bordered)
        }
    }

    private func actionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
    }
}

#Preview {
    RehearsalView(
        viewModel: RehearsalViewModel(
            scriptRepository: BundleScriptRepository(),
            transcriber: AppleAudioTranscriptionService(),
            speaker: AppleTextToSpeechService(),
            semanticComparator: AppleSemanticComparisonService()
        )
    )
}
