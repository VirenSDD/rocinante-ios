//
//  SessionView.swift
//  rocinante
//
//  Active rehearsal screen: shows current line, phase indicator, live
//  transcription (during listening) and context-aware primary actions.
//

import SwiftUI

struct SessionView: View {

    let viewModel: RehearsalViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                subtitle
                phaseBadge
                lineCard
            }
            .padding(20)
        }
        .safeAreaInset(edge: .bottom) {
            actionBar
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .padding(.top, 8)
                .background(.bar)
        }
        .navigationTitle(viewModel.script?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        // Haptic feedback tied to state transitions. The system respects
        // "Silence system haptics" and adapts to Reduce Motion.
        .sensoryFeedback(trigger: viewModel.phase) { oldPhase, newPhase in
            switch (oldPhase, newPhase) {
            case (_, .mismatch):
                // The line didn't pass. Gentle "error" pattern.
                return .error
            case (.validating, .appSpeaking),
                 (.validating, .listening),
                 (.validating, .finished):
                // Coming out of validation into any "moving forward" state
                // means the line was accepted.
                return .success
            default:
                return nil
            }
        }
    }

    // MARK: - Subtitle

    @ViewBuilder private var subtitle: some View {
        if let role = viewModel.script?.userRole {
            HStack(spacing: 6) {
                Image(systemName: "theatermasks.fill")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                Text("Interpretas a \(role.name)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Interpretas a \(role.name)")
        }
    }

    // MARK: - Phase badge

    private var phaseBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: phaseIcon)
                .symbolRenderingMode(.hierarchical)
                .symbolEffect(.pulse, options: .repeating, isActive: viewModel.phase == .listening)
                .foregroundStyle(phaseColor)
                .accessibilityHidden(true)
            Text(phaseLabel)
                .font(.callout.weight(.medium))
                .foregroundStyle(phaseColor)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(phaseColor.opacity(0.15), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(phaseLabel)
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: - Line card

    @ViewBuilder private var lineCard: some View {
        if case let .failed(message) = viewModel.phase {
            errorCard(message: message)
        } else if let line = viewModel.currentLine, let script = viewModel.script {
            VStack(alignment: .leading, spacing: 14) {
                if let speaker = script.role(of: line) {
                    Text(speaker.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                }

                Text(line.text)
                    .font(.title3)
                    .fontWeight(.regular)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)

                if viewModel.phase == .listening || viewModel.phase == .validating {
                    Divider().padding(.top, 2)
                    transcriptionField
                }

                if case let .mismatch(similarity, transcript) = viewModel.phase {
                    Divider().padding(.top, 2)
                    mismatchDetail(similarity: similarity, transcript: transcript)
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel(for: line, in: script))
        }
    }

    private var transcriptionField: some View {
        let isEmpty = viewModel.liveTranscription.trimmingCharacters(in: .whitespaces).isEmpty
        return Text(isEmpty ? "Empieza a hablar…" : viewModel.liveTranscription)
            .font(.body)
            .italic()
            .foregroundStyle(isEmpty ? Color.secondary : Color.primary)
            .accessibilityLabel(isEmpty ? "Esperando tu voz" : "Transcripción: \(viewModel.liveTranscription)")
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func mismatchDetail(similarity: Double, transcript: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Escuché: «\(transcript)»")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("Similitud: \(percentString(similarity))")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Escuché \(transcript). Similitud del \(percentString(similarity)).")
    }

    private func errorCard(message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Detalle del error", systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.red)
                .symbolRenderingMode(.hierarchical)

            Text(message)
                .font(.callout)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.red.opacity(0.3), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Error: \(message)")
    }

    // MARK: - Action bar

    @ViewBuilder private var actionBar: some View {
        switch viewModel.phase {
        case .idle, .ready, .loading:
            EmptyView()

        case .finished:
            HStack(spacing: 12) {
                Button {
                    if let scriptId = viewModel.script?.id,
                       let roleId = viewModel.script?.userRoleId {
                        viewModel.startRehearsal(scriptId: scriptId, as: roleId)
                    }
                } label: {
                    actionLabel("Repetir", icon: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .accessibilityHint("Vuelve a empezar este mismo ensayo")

                Button {
                    viewModel.returnToCatalog()
                } label: {
                    actionLabel("Volver al catálogo", icon: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .accessibilityHint("Termina el ensayo y vuelve a la lista de guiones")
            }

        case .failed:
            Button {
                viewModel.returnToCatalog()
            } label: {
                actionLabel("Volver al catálogo", icon: "chevron.backward")
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .accessibilityHint("Vuelve a la lista de guiones")

        case .mismatch:
            HStack(spacing: 12) {
                Button {
                    viewModel.processNextLine()
                } label: {
                    actionLabel("Reintentar", icon: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .accessibilityHint("Vuelve a escuchar esta línea")

                skipButton
            }

        case .listening:
            HStack(spacing: 12) {
                Button {
                    viewModel.validateUserSpeech(transcription: viewModel.liveTranscription)
                } label: {
                    actionLabel("He terminado", icon: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(viewModel.liveTranscription.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityHint("Confirma que has terminado de decir tu línea")

                skipButton
            }

        case .appSpeaking, .validating:
            EmptyView()
        }
    }

    /// Secondary action offered during the user's turn (and mismatch retry)
    /// for lines the recognizer can't resolve — e.g. a punchline that
    /// hinges on distinguishing near-homophones. Does not count as a
    /// successful attempt; the line is simply skipped and the flow moves on.
    private var skipButton: some View {
        Button {
            viewModel.skipCurrentLine()
        } label: {
            actionLabel("Saltar", icon: "forward.end.fill")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .accessibilityHint("Salta esta línea y pasa a la siguiente")
    }

    private func actionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
    }

    // MARK: - Phase mapping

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
        case .idle:            return "Listo"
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
        case .listening:         return .green
        case .appSpeaking:       return .blue
        case .validating:        return .orange
        case .mismatch, .failed: return .red
        case .finished:          return .green
        default:                 return .secondary
        }
    }

    // MARK: - Formatting

    private func percentString(_ value: Double) -> String {
        let clamped = max(0, min(1, value))
        return String(format: "%.0f%%", clamped * 100)
    }

    private func accessibilityLabel(for line: ScriptLine, in script: Script) -> String {
        let speaker = script.role(of: line)?.name ?? "Personaje"
        let ownership = script.isUserLine(line) ? "Tu turno" : "Turno de \(speaker)"
        return "\(ownership). Línea: \(line.text)"
    }
}
