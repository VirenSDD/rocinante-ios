//
//  RehearsalView.swift
//  rocinante
//
//  Minimalist SwiftUI view that renders either the script catalog (when no
//  script is selected) or the active rehearsal session (once one is picked).
//  Owns no domain logic — only reads `RehearsalViewModel` state and forwards
//  user intents back to it.
//

import SwiftUI

struct RehearsalView: View {

    let viewModel: RehearsalViewModel

    var body: some View {
        Group {
            if viewModel.script == nil {
                catalogScreen
            } else {
                rehearsalScreen
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemBackground))
    }

    // MARK: - Catalog

    @ViewBuilder private var catalogScreen: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Rocinante")
                    .font(.title2)
                    .fontWeight(.semibold)
                Text("Elige un guion y el papel que quieres interpretar")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if case let .failed(message) = viewModel.phase {
                errorCard(message: message)
            }

            if viewModel.availableScripts.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Cargando catálogo…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(viewModel.availableScripts) { summary in
                            catalogCard(summary: summary)
                        }
                    }
                }
            }
        }
    }

    private func catalogCard(summary: ScriptSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(summary.title)
                .font(.headline)
                .multilineTextAlignment(.leading)

            Text(summary.language.uppercased())
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            Divider()

            Text("Interpretar como:")
                .font(.footnote)
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(summary.roles) { role in
                        Button {
                            viewModel.startRehearsal(scriptId: summary.id, as: role.id)
                        } label: {
                            Text(role.name).font(.callout)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Rehearsal

    @ViewBuilder private var rehearsalScreen: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            phaseBadge
            lineCard
            Spacer()
            primaryAction
        }
    }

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

    @ViewBuilder private var lineCard: some View {
        if case let .failed(message) = viewModel.phase {
            errorCard(message: message)
        } else if let line = viewModel.currentLine, let script = viewModel.script {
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
        }
    }

    private func errorCard(message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Detalle del error")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.red)
                .textCase(.uppercase)

            Text(message)
                .font(.callout)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .multilineTextAlignment(.leading)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.red.opacity(0.3), lineWidth: 1)
        )
    }

    @ViewBuilder private var primaryAction: some View {
        switch viewModel.phase {
        case .idle, .ready:
            // Transitional; only shows the exit affordance.
            Button(role: .destructive) {
                viewModel.returnToCatalog()
            } label: {
                actionLabel("Volver al catálogo", icon: "chevron.left")
            }
            .buttonStyle(.bordered)

        case .finished, .failed:
            Button {
                viewModel.returnToCatalog()
            } label: {
                actionLabel("Volver al catálogo", icon: "chevron.left")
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
                    viewModel.returnToCatalog()
                } label: {
                    actionLabel("Salir", icon: "stop.fill")
                }
                .buttonStyle(.bordered)
            }

        case .listening:
            HStack(spacing: 12) {
                Button {
                    viewModel.validateUserSpeech(transcription: viewModel.liveTranscription)
                } label: {
                    actionLabel("He terminado", icon: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.liveTranscription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button(role: .destructive) {
                    viewModel.returnToCatalog()
                } label: {
                    actionLabel("Salir", icon: "stop.fill")
                }
                .buttonStyle(.bordered)
            }

        case .appSpeaking, .validating, .loading:
            Button(role: .destructive) {
                viewModel.returnToCatalog()
            } label: {
                actionLabel("Salir", icon: "stop.fill")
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
