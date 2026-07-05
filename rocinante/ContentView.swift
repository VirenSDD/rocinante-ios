//
//  ContentView.swift
//  rocinante
//
//  Composition Root: builds the persistence stack (`ModelContainer` +
//  `SwiftDataScriptRepository`), the audio/NLP adapters, wires them into
//  the `RehearsalViewModel`, seeds the store with the bundled JSONs on
//  first launch, and hands the whole thing to `RehearsalView`.
//

import SwiftUI
import SwiftData

struct ContentView: View {

    @State private var container: ModelContainer
    @State private var viewModel: RehearsalViewModel

    init() {
        // Build the persistence stack once at composition. All Persisted*
        // types live in the schema so relationships resolve at load.
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: PersistedScript.self, PersistedRole.self, PersistedScriptLine.self
            )
        } catch {
            // If SwiftData can't open the store there's nothing else the
            // app can do — fatalError surfaces the message in the crash log.
            fatalError("Failed to open SwiftData store: \(error)")
        }

        let repository = SwiftDataScriptRepository(container: container)
        let viewModel = RehearsalViewModel(
            scriptRepository: repository,
            transcriber: AppleAudioTranscriptionService(),
            speaker: AppleTextToSpeechService(),
            semanticComparator: AppleSemanticComparisonService()
        )

        self._container = State(initialValue: container)
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        RehearsalView(viewModel: viewModel)
            .task {
                // On first launch the store is empty — seed it from the
                // bundled JSONs so the user has something to play with
                // before creating their own scripts. Idempotent.
                if let repo = viewModel.repository as? SwiftDataScriptRepository {
                    try? await repo.seedIfEmpty(from: BundleScriptRepository())
                }
                await viewModel.loadCatalog()
            }
    }
}

#Preview {
    ContentView()
}
