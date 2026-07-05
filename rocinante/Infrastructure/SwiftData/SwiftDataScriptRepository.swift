//
//  SwiftDataScriptRepository.swift
//  rocinante
//
//  On-device implementation of `ScriptRepository` backed by SwiftData.
//  Bridges the persistence layer (`Persisted*` @Model classes) to the
//  pure-domain `Script`/`Role`/`ScriptLine` value types.
//
//  Seeding: `seedIfEmpty(from:)` copies bundled JSON scripts into the
//  store on first launch, so users see the sample content before they
//  add their own.
//

import Foundation
import SwiftData

@MainActor
public final class SwiftDataScriptRepository: ScriptRepository, @unchecked Sendable {

    private let container: ModelContainer

    public init(container: ModelContainer) {
        self.container = container
    }

    // MARK: - ScriptRepository

    public func availableScripts() async throws -> [ScriptSummary] {
        let context = container.mainContext
        let descriptor = FetchDescriptor<PersistedScript>(
            sortBy: [SortDescriptor(\.title, order: .forward)]
        )
        let scripts = try context.fetch(descriptor)
        return scripts.map { persisted in
            ScriptSummary(
                id: persisted.id,
                title: persisted.title,
                language: persisted.language,
                roles: persisted.roles.map { Role(id: $0.id, name: $0.name) }
            )
        }
    }

    public func loadScript(id: String) async throws -> Script {
        guard let persisted = try fetchScript(id: id) else {
            throw ScriptRepositoryError.notFound
        }
        return Self.toDomain(persisted)
    }

    public func save(_ script: Script) async throws {
        let context = container.mainContext
        do {
            if let existing = try fetchScript(id: script.id) {
                // Update in place: mutate scalars, replace relationships.
                existing.title = script.title
                existing.language = script.language
                existing.userRoleId = script.userRoleId

                // Delete old children explicitly. `.cascade` handles them if we
                // clear the array, but explicit deletion is clearer and lets
                // SwiftData reuse identifiers if the user re-added a role/line
                // with the same id in this edit session.
                for role in existing.roles { context.delete(role) }
                for line in existing.lines { context.delete(line) }
                existing.roles = script.roles.map { PersistedRole(id: $0.id, name: $0.name) }
                existing.lines = script.lines.map {
                    PersistedScriptLine(id: $0.id, roleId: $0.roleId, text: $0.text, order: $0.order)
                }
            } else {
                let persisted = PersistedScript(
                    id: script.id,
                    title: script.title,
                    language: script.language,
                    userRoleId: script.userRoleId
                )
                persisted.roles = script.roles.map { PersistedRole(id: $0.id, name: $0.name) }
                persisted.lines = script.lines.map {
                    PersistedScriptLine(id: $0.id, roleId: $0.roleId, text: $0.text, order: $0.order)
                }
                context.insert(persisted)
            }
            try context.save()
        } catch {
            throw ScriptRepositoryError.saveFailed(underlying: error)
        }
    }

    public func delete(id: String) async throws {
        let context = container.mainContext
        guard let persisted = try fetchScript(id: id) else {
            throw ScriptRepositoryError.notFound
        }
        context.delete(persisted)
        do {
            try context.save()
        } catch {
            throw ScriptRepositoryError.saveFailed(underlying: error)
        }
    }

    // MARK: - Seeding

    /// Copies each script returned by `source` into the local store, but only
    /// if the store is currently empty. Safe to call on every app launch.
    public func seedIfEmpty(from source: ScriptRepository) async throws {
        let existing = try await availableScripts()
        guard existing.isEmpty else { return }

        let summaries = try await source.availableScripts()
        for summary in summaries {
            let full = try await source.loadScript(id: summary.id)
            try await save(full)
        }
    }

    // MARK: - Private helpers

    private func fetchScript(id: String) throws -> PersistedScript? {
        let context = container.mainContext
        var descriptor = FetchDescriptor<PersistedScript>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private static func toDomain(_ persisted: PersistedScript) -> Script {
        Script(
            id: persisted.id,
            title: persisted.title,
            language: persisted.language,
            roles: persisted.roles.map { Role(id: $0.id, name: $0.name) },
            lines: persisted.lines.map {
                ScriptLine(id: $0.id, roleId: $0.roleId, text: $0.text, order: $0.order)
            },
            userRoleId: persisted.userRoleId
        )
    }
}
