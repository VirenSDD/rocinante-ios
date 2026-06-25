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

    private(set) var loadCallCount = 0

    init(scriptToReturn: Script) {
        self.scriptToReturn = scriptToReturn
    }

    func loadDefaultScript() async throws -> Script {
        loadCallCount += 1
        if let errorToThrow { throw errorToThrow }
        return scriptToReturn
    }
}
