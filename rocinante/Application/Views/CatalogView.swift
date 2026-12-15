//
//  CatalogView.swift
//  rocinante
//
//  Script picker. Shows the list of available scripts, lets the user
//  create a new one (+ toolbar button), edit existing ones (long-press
//  menu) and delete them (swipe).
//

import SwiftUI

struct CatalogView: View {

    let viewModel: RehearsalViewModel

    @State private var editorSession: EditorSession?
    @State private var scriptPendingDeletion: ScriptSummary?
    @State private var showingAbout = false

    var body: some View {
        Group {
            if viewModel.availableScripts.isEmpty {
                loadingState
            } else {
                scriptList
            }
        }
        .navigationTitle("Rocinante")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showingAbout = true
                } label: {
                    Label("Acerca de Rocinante", systemImage: "info.circle")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editorSession = .creating
                } label: {
                    Label("Nuevo guion", systemImage: "plus")
                }
                .accessibilityLabel("Crear un nuevo guion")
            }
        }
        .sheet(item: $editorSession) { session in
            editorSheet(for: session)
        }
        .sheet(isPresented: $showingAbout) {
            AboutView()
        }
        .confirmationDialog(
            "¿Eliminar guion?",
            isPresented: Binding(
                get: { scriptPendingDeletion != nil },
                set: { if !$0 { scriptPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: scriptPendingDeletion
        ) { summary in
            Button("Eliminar «\(summary.title)»", role: .destructive) {
                Task {
                    await viewModel.deleteScript(id: summary.id)
                    scriptPendingDeletion = nil
                }
            }
            Button("Cancelar", role: .cancel) {
                scriptPendingDeletion = nil
            }
        } message: { _ in
            Text("Esta acción no se puede deshacer.")
        }
    }

    // MARK: - Empty / loading state

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Cargando catálogo…")
                .font(.callout)
                .foregroundStyle(Color(.secondaryText))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Cargando catálogo de guiones")
    }

    // MARK: - Script list

    private var scriptList: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                sectionHeader

                if case let .failed(failure) = viewModel.phase {
                    FailureCard(failure: failure)
                }

                ForEach(viewModel.availableScripts) { summary in
                    CatalogRow(summary: summary) { roleId in
                        viewModel.startRehearsal(scriptId: summary.id, as: roleId)
                    } actions: {
                        scriptActions(for: summary)
                    }
                    .contextMenu { scriptActions(for: summary) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            scriptPendingDeletion = summary
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }

                        Button {
                            Task {
                                if let script = await viewModel.loadScript(id: summary.id) {
                                    editorSession = .editing(script)
                                }
                            }
                        } label: {
                            Label("Editar", systemImage: "pencil")
                        }
                        .tint(.accentColor)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
    }

    /// Edit and delete, offered both in the row's "Opciones" button and on a
    /// long press. The button needs no hidden gesture.
    @ViewBuilder
    private func scriptActions(for summary: ScriptSummary) -> some View {
        Button {
            Task {
                if let script = await viewModel.loadScript(id: summary.id) {
                    editorSession = .editing(script)
                }
            }
        } label: {
            Label("Editar", systemImage: "pencil")
        }

        Button(role: .destructive) {
            scriptPendingDeletion = summary
        } label: {
            Label("Eliminar", systemImage: "trash")
        }
    }

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Elige un guion y el papel que quieres interpretar.")
                .font(.subheadline)
                .foregroundStyle(Color(.secondaryText))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 4)
    }


    // MARK: - Editor sheet

    @ViewBuilder
    private func editorSheet(for session: EditorSession) -> some View {
        let editorVM: ScriptEditorViewModel = {
            switch session {
            case .creating:
                return ScriptEditorViewModel(scriptRepository: viewModel.repository)
            case .editing(let script):
                return ScriptEditorViewModel(scriptRepository: viewModel.repository, editing: script)
            }
        }()

        ScriptEditorView(viewModel: editorVM) {
            editorSession = nil
            Task { await viewModel.loadCatalog() }
        }
        .interactiveDismissDisabled(editorVM.isSaving)
    }
}

// MARK: - Editor session state

private enum EditorSession: Identifiable {
    case creating
    case editing(Script)

    var id: String {
        switch self {
        case .creating: return "new"
        case .editing(let script): return script.id
        }
    }
}

// MARK: - Row

private struct CatalogRow<Actions: View>: View {
    let summary: ScriptSummary
    let onSelectRole: (String) -> Void
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)

                    Text("\(localizedLanguageName(summary.language)) · \(summary.roles.count) \(summary.roles.count == 1 ? "personaje" : "personajes")")
                        .font(.caption)
                        .foregroundStyle(Color(.secondaryText))
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(summary.title), \(localizedLanguageName(summary.language)), \(summary.roles.count) personajes")
                .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 0)

                Menu {
                    actions()
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Opciones de \(summary.title)")
                .accessibilityInputLabels(["Opciones", "Opciones de \(summary.title)"])
            }

            Divider()

            Text("Interpretar como")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color(.secondaryText))
                .accessibilityHidden(true)

            // Wraps onto more lines so every character stays visible, however
            // many there are or however large the text size.
            FlowLayout(spacing: 8) {
                    ForEach(summary.roles) { role in
                        Button {
                            onSelectRole(role.id)
                        } label: {
                            Text(role.name)
                                .font(.callout.weight(.medium))
                                .padding(.horizontal, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(Color(.accentFill))
                        .accessibilityLabel("Empezar como \(role.name)")
                        .accessibilityInputLabels([role.name, "Empezar como \(role.name)"])
                        .accessibilityHint("Comienza el ensayo interpretando el papel de \(role.name)")
                    }
            }
            .padding(2)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func localizedLanguageName(_ bcp47: String) -> String {
        let locale = Locale(identifier: bcp47)
        let primary = bcp47.split(separator: "-").first.map(String.init) ?? bcp47
        return locale.localizedString(forLanguageCode: primary)?.capitalized ?? bcp47.uppercased()
    }
}
