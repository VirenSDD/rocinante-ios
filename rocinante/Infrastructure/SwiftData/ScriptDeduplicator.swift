//
//  ScriptDeduplicator.swift
//  rocinante
//
//  Without database unique constraints (CloudKit forbids them), two records
//  for the same script id can appear: a second device seeding the samples,
//  a future iCloud restore, or an import of a script that already exists.
//  This pass keeps one record per id and deletes the rest, following Apple's
//  documented de-duplication pattern for Core Data + CloudKit.
//
//  Survivor rule (deterministic, so every device converges on the same one):
//    1. latest `updatedAt`;
//    2. then more lines (an emptied copy loses to a complete one);
//    3. then earliest `createdAt`;
//    4. then the stable persistent identifier.
//

import Foundation
import SwiftData

enum ScriptDeduplicator {

    /// What the survivor rule needs to know about each copy. Kept separate
    /// from the model so the rule is unit-testable without a store.
    struct Candidate: Equatable {
        let id: String
        let updatedAt: Date
        let lineCount: Int
        let createdAt: Date
        let tieBreaker: String
    }

    /// Returns the candidates to delete: every copy except one per `id`.
    static func duplicatesToRemove(_ candidates: [Candidate]) -> [Candidate] {
        Dictionary(grouping: candidates, by: \.id).values.flatMap { copies -> [Candidate] in
            guard copies.count > 1 else { return [] }
            let survivor = copies.max { isPreferred($1, over: $0) }!
            return copies.filter { $0 != survivor }
        }
    }

    /// `true` when `a` should be kept rather than `b`.
    static func isPreferred(_ a: Candidate, over b: Candidate) -> Bool {
        if a.updatedAt != b.updatedAt { return a.updatedAt > b.updatedAt }
        if a.lineCount != b.lineCount { return a.lineCount > b.lineCount }
        if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
        return a.tieBreaker < b.tieBreaker
    }

    /// Deletes duplicate scripts in `context`. Returns how many were removed.
    /// The caller saves the context.
    @discardableResult
    static func run(in context: ModelContext) throws -> Int {
        let scripts = try context.fetch(FetchDescriptor<PersistedScript>())
        var byTieBreaker: [String: PersistedScript] = [:]
        let candidates = scripts.map { script -> Candidate in
            let key = String(describing: script.persistentModelID)
            byTieBreaker[key] = script
            return Candidate(
                id: script.id,
                updatedAt: script.updatedAt,
                lineCount: script.lines?.count ?? 0,
                createdAt: script.createdAt,
                tieBreaker: key
            )
        }
        let losers = duplicatesToRemove(candidates)
        for loser in losers {
            if let script = byTieBreaker[loser.tieBreaker] { context.delete(script) }
        }
        return losers.count
    }
}
