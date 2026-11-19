//
//  BundleScriptRepository.swift
//  rocinante
//
//  Concrete `ScriptRepository` that reads JSON files shipped in the app bundle.
//  Resource names are injectable so tests and future callers can bring their
//  own catalog.
//

import Foundation

public struct BundleScriptRepository: ScriptRepository {

    private let resourceNames: [String]
    private let bundle: Bundle

    public init(
        resourceNames: [String] = ["sample_script", "cuestion_de_honor"],
        bundle: Bundle = .main
    ) {
        self.resourceNames = resourceNames
        self.bundle = bundle
    }

    public func availableScripts() async throws -> [ScriptSummary] {
        // Load each resource, skipping any that fail to decode so a single
        // broken file doesn't take down the whole catalog. In production we'd
        // pipe those errors to a logger; for now silent skip is acceptable.
        var summaries: [ScriptSummary] = []
        for name in resourceNames {
            guard let script = try? loadFromResource(name: name) else { continue }
            summaries.append(
                ScriptSummary(
                    id: script.id,
                    title: script.title,
                    language: script.language,
                    roles: script.roles
                )
            )
        }
        return summaries
    }

    public func loadScript(id: String) async throws -> Script {
        for name in resourceNames {
            guard let script = try? loadFromResource(name: name) else { continue }
            if script.id == id { return script }
        }
        throw ScriptRepositoryError.notFound
    }

    /// Bundled JSONs are shipped read-only. Mutation lives in the
    /// on-device repository — use that instead.
    public func save(_ script: Script) async throws {
        throw ScriptRepositoryError.notSupported
    }

    public func delete(id: String) async throws {
        throw ScriptRepositoryError.notSupported
    }

    /// Bundled scripts never change at runtime.
    public func changes() -> AsyncStream<Void> {
        AsyncStream { _ in }
    }

    // MARK: - Private

    private func loadFromResource(name: String) throws -> Script {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw ScriptRepositoryError.notFound
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(Script.self, from: data)
        } catch {
            throw ScriptRepositoryError.decodingFailed(underlying: error)
        }
    }
}
