//
//  MockScriptRepository.swift
//  rocinanteTests
//
//  In-memory test double for `ScriptRepository`.
//

import Foundation
@testable import rocinante

final class MockScriptRepository: ScriptRepository, @unchecked Sendable {

    var scriptToReturn: Script
    var errorToThrow: Error?

    private(set) var availableScriptsCallCount = 0
    private(set) var loadScriptCallCount = 0
    private(set) var loadScriptRequestedIds: [String] = []
    private(set) var savedScripts: [Script] = []
    private(set) var deletedIds: [String] = []

    init(scriptToReturn: Script) {
        self.scriptToReturn = scriptToReturn
    }

    func availableScripts() async throws -> [ScriptSummary] {
        availableScriptsCallCount += 1
        if let errorToThrow { throw errorToThrow }
        return [
            ScriptSummary(
                id: scriptToReturn.id,
                title: scriptToReturn.title,
                language: scriptToReturn.language,
                roles: scriptToReturn.roles
            )
        ]
    }

    func loadScript(id: String) async throws -> Script {
        loadScriptCallCount += 1
        loadScriptRequestedIds.append(id)
        if let errorToThrow { throw errorToThrow }
        guard id == scriptToReturn.id else {
            throw ScriptRepositoryError.notFound
        }
        return scriptToReturn
    }

    func save(_ script: Script) async throws {
        if let errorToThrow { throw errorToThrow }
        savedScripts.append(script)
    }

    func delete(id: String) async throws {
        if let errorToThrow { throw errorToThrow }
        deletedIds.append(id)
    }

    // MARK: - Change notifications

    private var changeContinuations: [AsyncStream<Void>.Continuation] = []

    func changes() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        changeContinuations.append(continuation)
        return stream
    }

    /// Simulates data changing outside the current screen (import, iCloud).
    func emitChange() {
        changeContinuations.forEach { $0.yield() }
    }
}
