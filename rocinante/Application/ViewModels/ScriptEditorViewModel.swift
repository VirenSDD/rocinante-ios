//
//  ScriptEditorViewModel.swift
//  rocinante
//
//  Mutable draft of a script being created or edited. Order of lines
//  is implicit in the array — swapping/removing/inserting entries in
//  `lines` is the only way to change position (matching the UX rule
//  "the order comes from where the line is placed in the interface").
//

import Foundation
import Observation

@Observable
public final class ScriptEditorViewModel {

    // MARK: - Draft state

    public var title: String
    public var language: String
    public var roles: [Role]
    public var lines: [ScriptLine]

    /// Whether this session is editing an existing script (true) or
    /// creating a new one (false). Affects the toolbar title.
    public let isEditing: Bool

    /// Optional error surfaced by `save()`. Non-nil = the form failed
    /// to persist and the UI should show a banner.
    public var saveError: String?

    /// True while `save()` is in-flight so the button can show a spinner.
    public private(set) var isSaving: Bool = false

    // MARK: - Immutable identity of the draft

    /// Stable script id. Reused when editing so the repository upserts
    /// in place; freshly generated when creating.
    private let scriptId: String

    // MARK: - Dependencies

    private let scriptRepository: ScriptRepository

    // MARK: - Init

    /// Creates a blank draft for a NEW script.
    public init(scriptRepository: ScriptRepository) {
        self.scriptRepository = scriptRepository
        self.scriptId = UUID().uuidString
        self.title = ""
        self.language = "es-ES"
        self.roles = []
        self.lines = []
        self.isEditing = false
    }

    /// Creates a draft PRE-POPULATED from an existing script.
    public init(scriptRepository: ScriptRepository, editing script: Script) {
        self.scriptRepository = scriptRepository
        self.scriptId = script.id
        self.title = script.title
        self.language = script.language
        self.roles = script.roles
        self.lines = script.orderedLines
        self.isEditing = true
    }

    // MARK: - Roles

    /// Adds a new role with the given display name. Returns the created
    /// `Role` so the caller can pre-select it on a fresh line, for example.
    @discardableResult
    public func addRole(name: String) -> Role {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let role = Role(id: UUID().uuidString, name: trimmed.isEmpty ? "Personaje" : trimmed)
        roles.append(role)
        return role
    }

    public func removeRole(id: String) {
        roles.removeAll { $0.id == id }
        // Any lines that were assigned to the removed role become orphans.
        // Reassign them to the first remaining role to keep the script valid.
        if let fallback = roles.first {
            lines = lines.map { line in
                line.roleId == id
                    ? ScriptLine(id: line.id, roleId: fallback.id, text: line.text, order: line.order)
                    : line
            }
        }
    }

    public func renameRole(id: String, to newName: String) {
        guard let idx = roles.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        roles[idx] = Role(id: id, name: trimmed.isEmpty ? roles[idx].name : trimmed)
    }

    // MARK: - Lines

    /// Appends a new empty line, defaulting the speaker to the last-used
    /// role (feels natural in a conversation editor). If there are no
    /// roles yet, the caller is responsible for adding one first.
    public func addLine() {
        guard let roleId = lines.last?.roleId ?? roles.first?.id else { return }
        let newLine = ScriptLine(
            id: UUID().uuidString,
            roleId: roleId,
            text: "",
            order: lines.count
        )
        lines.append(newLine)
    }

    public func removeLine(id: String) {
        lines.removeAll { $0.id == id }
        reindexLineOrder()
    }

    public func moveLines(from source: IndexSet, to destination: Int) {
        // Manual reorder — avoids importing SwiftUI into the ViewModel
        // just for `Array.move(fromOffsets:toOffset:)`.
        let itemsToMove = source.sorted().map { lines[$0] }
        var mutable = lines
        for index in source.sorted(by: >) {
            mutable.remove(at: index)
        }
        let adjustedDestination = destination - source.filter { $0 < destination }.count
        for (offset, item) in itemsToMove.enumerated() {
            mutable.insert(item, at: adjustedDestination + offset)
        }
        lines = mutable
        reindexLineOrder()
    }

    public func updateLine(id: String, text: String? = nil, roleId: String? = nil) {
        guard let idx = lines.firstIndex(where: { $0.id == id }) else { return }
        let current = lines[idx]
        lines[idx] = ScriptLine(
            id: current.id,
            roleId: roleId ?? current.roleId,
            text: text ?? current.text,
            order: current.order
        )
    }

    // MARK: - Save

    /// Validates the draft and persists it. Returns `true` on success.
    /// Sets `saveError` when validation fails so the UI can surface it.
    public func save() async -> Bool {
        saveError = nil

        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        guard !trimmedTitle.isEmpty else {
            saveError = "El título no puede estar vacío."
            return false
        }
        guard !roles.isEmpty else {
            saveError = "Añade al menos un personaje."
            return false
        }
        guard !lines.isEmpty else {
            saveError = "Añade al menos una línea de diálogo."
            return false
        }
        guard lines.allSatisfy({ !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }) else {
            saveError = "Todas las líneas necesitan un texto."
            return false
        }

        let userRoleId = roles.first?.id ?? ""
        let script = Script(
            id: scriptId,
            title: trimmedTitle,
            language: language,
            roles: roles,
            lines: lines,
            userRoleId: userRoleId
        )

        isSaving = true
        defer { isSaving = false }

        do {
            try await scriptRepository.save(script)
            return true
        } catch {
            saveError = "No se pudo guardar: \(error)"
            return false
        }
    }

    // MARK: - Private

    /// After moves/removals, rewrite `order` to match the array positions.
    /// The domain `Script` constructor also sorts by `order`, but keeping
    /// them in sync here means the draft is round-trippable at any moment.
    private func reindexLineOrder() {
        lines = lines.enumerated().map { idx, line in
            ScriptLine(id: line.id, roleId: line.roleId, text: line.text, order: idx)
        }
    }
}
