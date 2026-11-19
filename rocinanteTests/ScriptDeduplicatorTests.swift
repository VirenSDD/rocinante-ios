//
//  ScriptDeduplicatorTests.swift
//  rocinanteTests
//

import XCTest
@testable import rocinante

@MainActor
final class ScriptDeduplicatorTests: XCTestCase {

    private func candidate(_ id: String, updated: TimeInterval = 0, lines: Int = 0,
                           created: TimeInterval = 0, tie: String) -> ScriptDeduplicator.Candidate {
        .init(id: id, updatedAt: Date(timeIntervalSince1970: updated), lineCount: lines,
              createdAt: Date(timeIntervalSince1970: created), tieBreaker: tie)
    }

    func test_uniqueIds_removeNothing() {
        let items = [candidate("a", tie: "1"), candidate("b", tie: "2")]
        XCTAssertTrue(ScriptDeduplicator.duplicatesToRemove(items).isEmpty)
    }

    func test_latestUpdateWins() {
        let old = candidate("a", updated: 100, lines: 50, tie: "1")
        let new = candidate("a", updated: 200, lines: 1, tie: "2")
        XCTAssertEqual(ScriptDeduplicator.duplicatesToRemove([old, new]), [old])
    }

    func test_sameUpdate_moreLinesWins() {
        let empty = candidate("a", updated: 100, lines: 0, tie: "1")
        let full = candidate("a", updated: 100, lines: 4, tie: "2")
        XCTAssertEqual(ScriptDeduplicator.duplicatesToRemove([full, empty]), [empty])
    }

    func test_thenEarliestCreatedWins() {
        let first = candidate("a", updated: 100, lines: 4, created: 10, tie: "2")
        let second = candidate("a", updated: 100, lines: 4, created: 20, tie: "1")
        XCTAssertEqual(ScriptDeduplicator.duplicatesToRemove([second, first]), [second])
    }

    func test_fullTie_isDeterministic() {
        let x = candidate("a", tie: "x")
        let y = candidate("a", tie: "y")
        XCTAssertEqual(ScriptDeduplicator.duplicatesToRemove([x, y]), [y])
        XCTAssertEqual(ScriptDeduplicator.duplicatesToRemove([y, x]), [y])
    }

    func test_threeCopies_keepsOne() {
        let items = [candidate("a", updated: 1, tie: "1"), candidate("a", updated: 3, tie: "2"),
                     candidate("a", updated: 2, tie: "3"), candidate("b", tie: "4")]
        let removed = ScriptDeduplicator.duplicatesToRemove(items)
        XCTAssertEqual(Set(removed.map(\.tieBreaker)), ["1", "3"])
    }
}
