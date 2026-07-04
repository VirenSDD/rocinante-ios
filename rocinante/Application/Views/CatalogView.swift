//
//  CatalogView.swift
//  rocinante
//
//  Script picker. Shows the list of available scripts and lets the user
//  choose a role to start rehearsing.
//

import SwiftUI

struct CatalogView: View {

    let viewModel: RehearsalViewModel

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
    }

    // MARK: - Empty / loading state

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Cargando catálogo…")
                .font(.callout)
                .foregroundStyle(.secondary)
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

                if case let .failed(message) = viewModel.phase {
                    errorCard(message: message)
                }

                ForEach(viewModel.availableScripts) { summary in
                    CatalogRow(summary: summary) { roleId in
                        viewModel.startRehearsal(scriptId: summary.id, as: roleId)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
    }

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Elige un guion y el papel que quieres interpretar.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 4)
    }

    private func errorCard(message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Detalle del error", systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.red)
                .labelStyle(.titleAndIcon)

            Text(message)
                .font(.callout)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.red.opacity(0.3), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Error: \(message)")
    }
}

// MARK: - Row

private struct CatalogRow: View {
    let summary: ScriptSummary
    let onSelectRole: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(summary.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                Text(localizedLanguageName(summary.language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(summary.title), \(localizedLanguageName(summary.language))")

            Divider()

            Text("Interpretar como")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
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
                        .tint(.accentColor)
                        .accessibilityLabel("Empezar como \(role.name)")
                        .accessibilityHint("Comienza el ensayo interpretando el papel de \(role.name)")
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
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
