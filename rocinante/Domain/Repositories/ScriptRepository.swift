//
//  ScriptRepository.swift
//  rocinante
//
//  Domain port for retrieving `Script` aggregates.
//  Split into a lightweight catalog listing (`availableScripts`) and a full
//  load (`loadScript(id:)`) so implementations backed by remote storage
//  can keep the picker cheap without downloading every script.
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
}

public protocol ScriptRepository: Sendable {
    /// Returns all scripts currently available in this repository as lightweight
    /// summaries. Implementations backed by remote storage should keep this
    /// call cheap (do NOT download full script contents here).
    func availableScripts() async throws -> [ScriptSummary]

    /// Loads the full `Script` aggregate by its identifier.
    func loadScript(id: String) async throws -> Script
}
