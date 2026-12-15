//
//  ScriptEditorView.swift
//  rocinante
//
//  Form-based editor for creating or updating a script.
//  Structure: title/language → roles → lines. Lines are reorderable
//  via drag; order is implicit in the array position (as requested).
//

import SwiftUI

struct ScriptEditorView: View {

    @Bindable var viewModel: ScriptEditorViewModel

    /// Injected by the presenting sheet so we can dismiss ourselves on
    /// successful save or cancel.
    var onDismiss: () -> Void

    @State private var newRoleName: String = ""
    @FocusState private var focusedField: Field?

    fileprivate enum Field: Hashable {
        case title
        case roleName
        case line(String)
    }

    var body: some View {
        NavigationStack {
            Form {
                metadataSection
                rolesSection
                linesSection
                if let error = viewModel.saveError {
                    Section {
                        Label {
                            Text(error)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        }
                        .font(.callout)
                    }
                }
            }
            .navigationTitle(viewModel.isEditing ? "Editar guion" : "Nuevo guion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
    }

    // MARK: - Sections

    private var metadataSection: some View {
        Section {
            // Vertical so long titles wrap at large text sizes; a title is
            // still one line, so Return is dropped.
            TextField("Título", text: $viewModel.title, axis: .vertical)
                .onChange(of: viewModel.title) { _, newValue in
                    if newValue.contains("\n") {
                        viewModel.title = newValue.replacingOccurrences(of: "\n", with: "")
                        focusedField = nil
                    }
                }
                .focused($focusedField, equals: .title)
                .textInputAutocapitalization(.sentences)
                .accessibilityLabel("Título del guion")

            Picker("Idioma", selection: $viewModel.language) {
                ForEach(supportedLanguages, id: \.self) { code in
                    Text(languageDisplay(code)).tag(code)
                }
            }
            .accessibilityLabel("Idioma del guion")
        } header: {
            SectionTitle("Detalles")
        }
    }

    private var rolesSection: some View {
        Section {
            ForEach(viewModel.roles) { role in
                RoleRow(
                    role: role,
                    onRename: { newName in
                        viewModel.renameRole(id: role.id, to: newName)
                    },
                    onDelete: {
                        viewModel.removeRole(id: role.id)
                    }
                )
            }

            HStack {
                TextField("Nuevo personaje", text: $newRoleName)
                    .textInputAutocapitalization(.words)
                    .focused($focusedField, equals: .roleName)
                    .submitLabel(.done)
                    .onSubmit(addRoleFromField)
                    .accessibilityLabel("Nombre del nuevo personaje")

                Button {
                    addRoleFromField()
                } label: {
                    Label("Añadir", systemImage: "plus.circle.fill")
                        .labelStyle(.iconOnly)
                        .imageScale(.large)
                        .symbolRenderingMode(.hierarchical)
                }
                .disabled(newRoleName.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Añadir personaje")
            }
        } header: {
            SectionTitle("Personajes")
        }
    }

    private var linesSection: some View {
        Section {
            if viewModel.lines.isEmpty {
                Text("Añade la primera línea de diálogo.")
                    .font(.callout)
                    .foregroundStyle(Color(.secondaryText))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            ForEach(viewModel.lines) { line in
                LineRow(
                    line: line,
                    roles: viewModel.roles,
                    focus: $focusedField,
                    onRoleChange: { newRoleId in
                        viewModel.updateLine(id: line.id, roleId: newRoleId)
                    },
                    onTextChange: { newText in
                        viewModel.updateLine(id: line.id, text: newText)
                    },
                    onDelete: {
                        viewModel.removeLine(id: line.id)
                    }
                )
            }
            .onMove { source, destination in
                viewModel.moveLines(from: source, to: destination)
            }

            Button {
                addLineAndFocus()
            } label: {
                Label("Añadir línea", systemImage: "plus.circle.fill")
                    .symbolRenderingMode(.hierarchical)
            }
            .disabled(viewModel.roles.isEmpty)
            .accessibilityHint(viewModel.roles.isEmpty
                               ? "Primero añade un personaje"
                               : "Añade una nueva línea de diálogo")
        } header: {
            HStack {
                SectionTitle("Diálogo")
                Spacer()
                if !viewModel.lines.isEmpty {
                    EditButton()
                        .font(.footnote)
                        .accessibilityLabel("Reordenar líneas")
                        .accessibilityInputLabels(["Reordenar líneas", "Editar"])
                }
            }
        } footer: {
            Text("Arrastra las líneas para cambiar su orden.")
                .font(.footnote)
                .foregroundStyle(Color(.secondaryText))
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancelar") {
                onDismiss()
            }
            .accessibilityHint("Descarta los cambios y vuelve al catálogo")
        }
        ToolbarItem(placement: .confirmationAction) {
            Button {
                Task {
                    let ok = await viewModel.save()
                    if ok { onDismiss() }
                }
            } label: {
                if viewModel.isSaving {
                    ProgressView()
                } else {
                    Text("Guardar").fontWeight(.semibold)
                }
            }
            .disabled(viewModel.isSaving)
        }
    }

    // MARK: - Helpers

    private func addRoleFromField() {
        let trimmed = newRoleName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        viewModel.addRole(name: trimmed)
        newRoleName = ""
    }

    private func addLineAndFocus() {
        viewModel.addLine()
        if let newId = viewModel.lines.last?.id {
            focusedField = .line(newId)
        }
    }

    private var supportedLanguages: [String] {
        // Kept short and pragmatic: languages with on-device speech
        // recognition and synthesis voices on current iPhones.
        ["es-ES", "en-US", "fr-FR", "it-IT", "de-DE", "pt-BR"]
    }

    private func languageDisplay(_ code: String) -> String {
        let locale = Locale(identifier: code)
        let primary = code.split(separator: "-").first.map(String.init) ?? code
        return locale.localizedString(forLanguageCode: primary)?.capitalized ?? code
    }
}

// MARK: - Role row

private struct RoleRow: View {
    let role: Role
    let onRename: (String) -> Void
    let onDelete: () -> Void

    @State private var editingName: String
    @FocusState private var isFocused: Bool

    init(role: Role, onRename: @escaping (String) -> Void, onDelete: @escaping () -> Void) {
        self.role = role
        self.onRename = onRename
        self.onDelete = onDelete
        self._editingName = State(initialValue: role.name)
    }

    var body: some View {
        HStack {
            TextField("Nombre", text: $editingName, axis: .vertical)
                .focused($isFocused)
                .onChange(of: editingName) { _, newValue in
                    if newValue.contains("\n") {
                        editingName = newValue.replacingOccurrences(of: "\n", with: "")
                        isFocused = false
                    } else {
                        onRename(newValue)
                    }
                }
                .accessibilityLabel("Nombre del personaje \(role.name)")

            Spacer(minLength: 8)

            Button(role: .destructive) {
                onDelete()
            } label: {
                Image(systemName: "minus.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .imageScale(.large)
                    .foregroundStyle(.red)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Eliminar personaje \(role.name)")
        }
    }
}

// MARK: - Line row

private struct LineRow: View {
    let line: ScriptLine
    let roles: [Role]
    @FocusState.Binding var focus: ScriptEditorView.Field?
    let onRoleChange: (String) -> Void
    let onTextChange: (String) -> Void
    let onDelete: () -> Void

    @State private var text: String

    init(
        line: ScriptLine,
        roles: [Role],
        focus: FocusState<ScriptEditorView.Field?>.Binding,
        onRoleChange: @escaping (String) -> Void,
        onTextChange: @escaping (String) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.line = line
        self.roles = roles
        self._focus = focus
        self.onRoleChange = onRoleChange
        self.onTextChange = onTextChange
        self.onDelete = onDelete
        self._text = State(initialValue: line.text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Menu {
                    ForEach(roles) { role in
                        Button {
                            onRoleChange(role.id)
                        } label: {
                            if role.id == line.roleId {
                                Label(role.name, systemImage: "checkmark")
                            } else {
                                Text(role.name)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(currentRoleName)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color(.secondaryText))
                            .textCase(.uppercase)
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                            .foregroundStyle(Color(.secondaryText))
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Personaje que dice esta línea")
                .accessibilityValue(currentRoleName)

                Spacer()

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "minus.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.red)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Eliminar esta línea")
            }

            TextField("Texto de la línea", text: $text, axis: .vertical)
                .lineLimit(1...8)
                .focused($focus, equals: .line(line.id))
                .onChange(of: text) { _, newValue in
                    onTextChange(newValue)
                }
                .textInputAutocapitalization(.sentences)
                .accessibilityLabel("Texto de la línea")
        }
        .padding(.vertical, 4)
    }

    private var currentRoleName: String {
        roles.first(where: { $0.id == line.roleId })?.name ?? "Personaje"
    }
}
