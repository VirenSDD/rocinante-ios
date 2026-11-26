//
//  SwiftDataScriptRepository.swift
//  rocinante
//
//  `ScriptRepository` backed by SwiftData (models in `SchemaV2.swift`).
//
//  Rules this type keeps (see T0 in docs/specs/theatre-ui.md):
//    - Roles and lines are only ever looked up through their parent script;
//      their ids are unique within a script, not globally.
//    - `save` is an upsert by script id and updates children in place
//      (insert new, update changed, delete removed).
//    - Every write notifies `changes()` observers.
//

import Foundation
import SwiftData

@MainActor
public final class SwiftDataScriptRepository: ScriptRepository, @unchecked Sendable {

    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private var observers: [UUID: AsyncStream<Void>.Continuation] = [:]

    public init(container: ModelContainer) {
        self.container = container
    }

    // MARK: - ScriptRepository

    public func availableScripts() async throws -> [ScriptSummary] {
        let descriptor = FetchDescriptor<PersistedScript>(
            sortBy: [SortDescriptor(\.title, order: .forward)]
        )
        return try context.fetch(descriptor).map { persisted in
            ScriptSummary(
                id: persisted.id,
                title: persisted.title,
                language: persisted.language,
                roles: Self.orderedRoles(of: persisted).map { Role(id: $0.id, name: $0.name) }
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
        do {
            let now = Date()
            if let existing = try fetchScript(id: script.id) {
                existing.title = script.title
                existing.language = script.language
                existing.userRoleId = script.userRoleId
                existing.updatedAt = now
                syncChildren(of: existing, to: script)
            } else {
                let persisted = PersistedScript(
                    id: script.id,
                    title: script.title,
                    language: script.language,
                    userRoleId: script.userRoleId
                )
                persisted.createdAt = now
                persisted.updatedAt = now
                context.insert(persisted)
                syncChildren(of: persisted, to: script)
            }
            try context.save()
        } catch {
            throw ScriptRepositoryError.saveFailed(underlying: error)
        }
        notifyObservers()
    }

    public func delete(id: String) async throws {
        let copies = try fetchAllCopies(id: id)
        guard !copies.isEmpty else { throw ScriptRepositoryError.notFound }
        copies.forEach(context.delete)
        do {
            try context.save()
        } catch {
            throw ScriptRepositoryError.saveFailed(underlying: error)
        }
        notifyObservers()
    }

    public func changes() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        observers[UUID()] = continuation
        return stream
    }

    // MARK: - Samples

    /// Brings the bundled sample scripts up to date. Safe to call on every
    /// launch:
    ///   - adds samples that are missing (by script id), marked `isSample`;
    ///   - repairs samples that have no lines left: before T0, line ids were
    ///     globally unique, so two samples sharing ids like "l1" lost lines
    ///     to each other (the Quijote scene ended up empty);
    ///   - corrects sample lines still holding a known old text and deletes
    ///     retired samples (`SampleCorrections`);
    ///   - then removes duplicate copies (`ScriptDeduplicator`).
    /// Samples the user edited are otherwise left alone.
    public func seedSamples(
        from source: ScriptRepository,
        corrections: SampleCorrections.Table = SampleCorrections.all,
        retiredSampleIDs: Set<String> = SampleCorrections.retiredSampleIDs
    ) async throws {
        var changed = false
        // Retired samples (e.g. removed for copyright) go away, edits included:
        // the reason they were retired applies to edited copies too.
        for id in retiredSampleIDs {
            let retired = try fetchAllCopies(id: id).filter(\.isSample)
            retired.forEach(context.delete)
            if !retired.isEmpty { changed = true }
        }
        for summary in try await source.availableScripts() {
            let sample = try await source.loadScript(id: summary.id)
            if let existing = try fetchScript(id: sample.id) {
                if !existing.isSample {
                    existing.isSample = true
                    changed = true
                }
                if (existing.lines ?? []).isEmpty, !sample.lines.isEmpty {
                    syncChildren(of: existing, to: sample)
                    existing.updatedAt = Date()
                    changed = true
                } else if applyCorrections(corrections[sample.id] ?? [:], to: existing, from: sample) {
                    existing.updatedAt = Date()
                    changed = true
                }
            } else {
                let persisted = PersistedScript(
                    id: sample.id,
                    title: sample.title,
                    language: sample.language,
                    userRoleId: sample.userRoleId
                )
                persisted.isSample = true
                persisted.createdAt = Date()
                persisted.updatedAt = persisted.createdAt
                context.insert(persisted)
                syncChildren(of: persisted, to: sample)
                changed = true
            }
        }
        if try ScriptDeduplicator.run(in: context) > 0 { changed = true }
        guard changed else { return }
        do {
            try context.save()
        } catch {
            throw ScriptRepositoryError.saveFailed(underlying: error)
        }
        notifyObservers()
    }

    // MARK: - Private

    /// Replaces the text of sample lines still holding a known previous
    /// version with the bundled text. Lines the user changed are left alone.
    /// Returns whether anything changed.
    private func applyCorrections(
        _ previousTexts: [String: Set<String>],
        to persisted: PersistedScript,
        from sample: Script
    ) -> Bool {
        guard !previousTexts.isEmpty else { return false }
        var changed = false
        for line in persisted.lines ?? [] {
            guard let olds = previousTexts[line.id], olds.contains(line.text),
                  let current = sample.lines.first(where: { $0.id == line.id })?.text,
                  current != line.text else { continue }
            line.text = current
            changed = true
        }
        return changed
    }

    /// Makes `persisted`'s roles and lines match `script`, touching only what
    /// differs: existing records are updated by id, new ones inserted and
    /// removed ones deleted. Editing one line changes one line record.
    private func syncChildren(of persisted: PersistedScript, to script: Script) {
        // Roles
        var rolesById: [String: PersistedRole] = [:]
        for role in persisted.roles ?? [] {
            if rolesById[role.id] == nil { rolesById[role.id] = role } else { context.delete(role) }
        }
        var keptRoles: [PersistedRole] = []
        for (index, role) in script.roles.enumerated() {
            if let existing = rolesById.removeValue(forKey: role.id) {
                if existing.name != role.name { existing.name = role.name }
                if existing.order != index { existing.order = index }
                keptRoles.append(existing)
            } else {
                keptRoles.append(PersistedRole(id: role.id, name: role.name, order: index))
            }
        }
        rolesById.values.forEach(context.delete)
        persisted.roles = keptRoles

        // Lines
        var linesById: [String: PersistedScriptLine] = [:]
        for line in persisted.lines ?? [] {
            if linesById[line.id] == nil { linesById[line.id] = line } else { context.delete(line) }
        }
        var keptLines: [PersistedScriptLine] = []
        for line in script.lines {
            if let existing = linesById.removeValue(forKey: line.id) {
                if existing.roleId != line.roleId { existing.roleId = line.roleId }
                if existing.text != line.text { existing.text = line.text }
                if existing.order != line.order { existing.order = line.order }
                keptLines.append(existing)
            } else {
                keptLines.append(
                    PersistedScriptLine(id: line.id, roleId: line.roleId, text: line.text, order: line.order)
                )
            }
        }
        linesById.values.forEach(context.delete)
        persisted.lines = keptLines
    }

    /// The copy of the script with this id. If duplicates exist (until the
    /// deduplicator runs), picks the same survivor the deduplicator would.
    private func fetchScript(id: String) throws -> PersistedScript? {
        try fetchAllCopies(id: id).max { a, b in
            ScriptDeduplicator.isPreferred(Self.candidate(b), over: Self.candidate(a))
        }
    }

    private func fetchAllCopies(id: String) throws -> [PersistedScript] {
        try context.fetch(FetchDescriptor<PersistedScript>(predicate: #Predicate { $0.id == id }))
    }

    /// Notifies every observer, dropping those whose stream has ended.
    private func notifyObservers() {
        for (token, continuation) in observers {
            if case .terminated = continuation.yield() { observers[token] = nil }
        }
    }

    private static func candidate(_ script: PersistedScript) -> ScriptDeduplicator.Candidate {
        ScriptDeduplicator.Candidate(
            id: script.id,
            updatedAt: script.updatedAt,
            lineCount: script.lines?.count ?? 0,
            createdAt: script.createdAt,
            tieBreaker: String(describing: script.persistentModelID)
        )
    }

    private static func orderedRoles(of script: PersistedScript) -> [PersistedRole] {
        (script.roles ?? []).sorted { ($0.order, $0.name, $0.id) < ($1.order, $1.name, $1.id) }
    }

    private static func toDomain(_ persisted: PersistedScript) -> Script {
        Script(
            id: persisted.id,
            title: persisted.title,
            language: persisted.language,
            roles: orderedRoles(of: persisted).map { Role(id: $0.id, name: $0.name) },
            lines: (persisted.lines ?? [])
                .sorted { ($0.order, $0.id) < ($1.order, $1.id) }
                .map { ScriptLine(id: $0.id, roleId: $0.roleId, text: $0.text, order: $0.order) },
            userRoleId: persisted.userRoleId
        )
    }
}
