//
//  ContentView.swift
//  rocinante
//
//  Composition Root: builds the persistence stack (`PersistenceStack` +
//  `SwiftDataScriptRepository`), the audio and line-matching adapters, wires
//  them into the `RehearsalViewModel`, brings the bundled sample scripts up
//  to date, and hands the whole thing to `RehearsalView`.
//
//  If the store can't be opened, shows `StoreErrorView` instead of crashing.
//

import SwiftUI
import SwiftData

struct ContentView: View {

    private enum Stage {
        case ready(container: ModelContainer, viewModel: RehearsalViewModel)
        case failed(message: String)
    }

    @State private var stage: Stage = ContentView.bootstrap()

    var body: some View {
        switch stage {
        case let .ready(_, viewModel):
            RehearsalView(viewModel: viewModel)
                #if DEBUG
                .preferredColorScheme(UITestSupport.colorScheme)
                #endif
                .task {
                    if let repo = viewModel.repository as? SwiftDataScriptRepository {
                        try? await repo.seedSamples(from: BundleScriptRepository())
                    }
                    await viewModel.loadCatalog()
                }

        case let .failed(message):
            StoreErrorView(message: message) {
                try? PersistenceStack.deleteDefaultStore()
                stage = ContentView.bootstrap()
            }
        }
    }

    private static func bootstrap() -> Stage {
        do {
            #if DEBUG
            if UITestSupport.isActive {
                return ready(
                    container: try PersistenceStack.makeContainer(inMemory: true),
                    transcriber: UITestSupport.makeTranscriber(),
                    speaker: UITestSupport.makeSpeaker()
                )
            }
            #endif
            return ready(
                container: try PersistenceStack.makeContainer(),
                transcriber: AppleAudioTranscriptionService(),
                speaker: AppleTextToSpeechService()
            )
        } catch {
            return .failed(message: String(describing: error))
        }
    }

    private static func ready(
        container: ModelContainer,
        transcriber: AudioTranscriptionService,
        speaker: TextToSpeechService
    ) -> Stage {
        let viewModel = RehearsalViewModel(
            scriptRepository: SwiftDataScriptRepository(container: container),
            transcriber: transcriber,
            speaker: speaker,
            semanticComparator: WordMatchComparisonService()
        )
        return .ready(container: container, viewModel: viewModel)
    }
}

/// Shown when the local store can't be opened. Resetting deletes every
/// script on this device, so it needs an explicit confirmation.
private struct StoreErrorView: View {
    let message: String
    let onReset: () -> Void

    @State private var confirmingReset = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.system(size: 48))
                    .foregroundStyle(.red)
                    .accessibilityHidden(true)

                Text("No se pueden abrir tus guiones")
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.center)

                Text("Cierra la app y vuelve a abrirla. Si el problema continúa, puedes restablecer los datos locales: se borrarán los guiones guardados en este dispositivo.")
                    .font(.body)
                    .foregroundStyle(Color(.secondaryText))
                    .multilineTextAlignment(.center)

                Button(role: .destructive) {
                    confirmingReset = true
                } label: {
                    Label("Restablecer datos locales", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(.red)

                DisclosureGroup("Detalle técnico") {
                    Text(message)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.footnote)
            }
            .padding(24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .confirmationDialog(
            "¿Borrar todos los guiones de este dispositivo?",
            isPresented: $confirmingReset,
            titleVisibility: .visible
        ) {
            Button("Borrar y empezar de nuevo", role: .destructive, action: onReset)
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Esta acción no se puede deshacer.")
        }
    }
}

#Preview("Store error") {
    StoreErrorView(message: "SwiftDataError(_error: .loadIssueModelContainer)") {}
}
