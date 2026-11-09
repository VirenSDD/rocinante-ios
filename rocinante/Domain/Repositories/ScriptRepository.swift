//
//  ScriptRepository.swift
//  rocinante
//
//  Domain port for retrieving and mutating `Script` aggregates.
//  Split so implementations backed by remote storage can keep the
//  catalog listing cheap without downloading full contents.
//

import Foundation

/// Lightweight description of a script for a picker UI. Contains just enough
/// to render an entry and offer role choices, without the (potentially large)
/// list of lines.
public struct ScriptSummary: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let title: String
    public let language: String
    public let roles: [Role]

    public init(id: String, title: String, language: String, roles: [Role]) {
        self.id = id
        self.title = title
        self.language = language
        self.roles = roles
    }
}

public enum ScriptRepositoryError: Error, Sendable {
    case notFound
    case decodingFailed(underlying: Error)
    case saveFailed(underlying: Error)
    case notSupported
}

public protocol ScriptRepository: Sendable {
    /// Returns all scripts currently available in this repository as lightweight
    /// summaries. Implementations backed by remote storage should keep this
    /// call cheap (do NOT download full script contents here).
    func availableScripts() async throws -> [ScriptSummary]

    /// Loads the full `Script` aggregate by its identifier.
    func loadScript(id: String) async throws -> Script

    /// Creates or updates a script (upsert by `id`).
    /// Read-only implementations (bundled JSON, remote cache) should throw
    /// `ScriptRepositoryError.notSupported`.
    func save(_ script: Script) async throws

    /// Removes the script with the given id, if it exists.
    /// Read-only implementations should throw `.notSupported`.
    func delete(id: String) async throws

    /// Emits whenever the stored scripts change: saves and deletes today,
    /// imports and iCloud changes later. Each call returns an independent
    /// stream. Read-only implementations return a stream that never emits.
    func changes() -> AsyncStream<Void>
}
