//
//  ScriptRepository.swift
//  rocinante
//
//  Domain port for retrieving `Script` aggregates. The infrastructure
//  layer provides the concrete adapter (e.g. `BundleScriptRepository`).
//

import Foundation

public enum ScriptRepositoryError: Error, Sendable {
    case notFound
    case decodingFailed(underlying: Error)
}

public protocol ScriptRepository: Sendable {
    /// Loads the default bundled script. Useful while the catalog isn't
    /// backed by a remote/local DB yet.
    func loadDefaultScript() async throws -> Script
}
