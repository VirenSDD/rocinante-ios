//
//  ContentView.swift
//  rocinante
//
//  Composition Root: builds the concrete infrastructure adapters, wires
//  them into the `RehearsalViewModel` and hands it to `RehearsalView`.
//  This is the only place that knows about the Apple-backed implementations;
//  swapping them for fakes/mocks happens here, not inside the views.
//

import SwiftUI

struct ContentView: View {

    @State private var viewModel = RehearsalViewModel(
        scriptRepository: BundleScriptRepository(),
        transcriber: AppleAudioTranscriptionService(),
        speaker: AppleTextToSpeechService(),
        semanticComparator: AppleSemanticComparisonService()
    )

    var body: some View {
        RehearsalView(viewModel: viewModel)
            .task {
                // Populate the catalog on first appear so the picker is ready.
                await viewModel.loadCatalog()
            }
    }
}

#Preview {
    ContentView()
}
