//
//  RehearsalView.swift
//  rocinante
//
//  Root view of the rehearsal experience. Wraps everything in a
//  `NavigationStack`, showing the catalog as the root screen and pushing
//  `SessionView` when the user selects a script.
//
//  Using the system's `NavigationStack` + `navigationDestination(item:)`
//  gets us: standard back button, native push/pop animations, and — on
//  iOS versions that support it — automatic Liquid Glass adoption for
//  the toolbar and system controls.
//

import SwiftUI

struct RehearsalView: View {

    @Bindable var viewModel: RehearsalViewModel

    var body: some View {
        NavigationStack {
            CatalogView(viewModel: viewModel)
                .navigationDestination(item: selectedScriptBinding) { _ in
                    SessionView(viewModel: viewModel)
                }
        }
    }

    /// Bridges the ViewModel's `script` (read-only) into a
    /// `Binding<Script?>` that the `NavigationStack` can drive.
    /// Setting the binding to `nil` (which happens when the user taps the
    /// standard back button) is interpreted as "leave the rehearsal".
    private var selectedScriptBinding: Binding<Script?> {
        Binding<Script?>(
            get: { viewModel.script },
            set: { newValue in
                if newValue == nil {
                    viewModel.returnToCatalog()
                }
            }
        )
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
