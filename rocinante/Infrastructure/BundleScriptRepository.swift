//
//  BundleScriptRepository.swift
//  rocinante
//
//  Concrete `ScriptRepository` that reads a JSON file shipped in the app bundle.
//

import Foundation

public struct BundleScriptRepository: ScriptRepository {

    private let resourceName: String
    private let bundle: Bundle

    public init(resourceName: String = "sample_script", bundle: Bundle = .main) {
        self.resourceName = resourceName
        self.bundle = bundle
    }

    public func loadDefaultScript() async throws -> Script {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json") else {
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
