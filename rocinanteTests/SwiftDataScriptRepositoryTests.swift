//
//  SwiftDataScriptRepositoryTests.swift
//  rocinanteTests
//
//  Repository behaviour against an in-memory SwiftData store (T0).
//

import XCTest
import SwiftData
@testable import rocinante

/// Read-only source of sample scripts, standing in for the bundled JSON.
struct StubScriptSource: ScriptRepository {
    let scripts: [Script]
    func availableScripts() async throws -> [ScriptSummary] {
        scripts.map { ScriptSummary(id: $0.id, title: $0.title, language: $0.language, roles: $0.roles) }
    }
    func loadScript(id: String) async throws -> Script {
        guard let s = scripts.first(where: { $0.id == id }) else { throw ScriptRepositoryError.notFound }
        return s
    }
    func save(_ script: Script) async throws { throw ScriptRepositoryError.notSupported }
    func delete(id: String) async throws { throw ScriptRepositoryError.notSupported }
    func changes() -> AsyncStream<Void> { AsyncStream { _ in } }
}

@MainActor
enum Fixtures {
    /// A script whose role and line ids are readable and NOT globally unique,
    /// like the bundled JSONs ("marido", "l1"…).
    static func script(id: String, title: String, lineCount: Int = 3, roleIds: [String] = ["marido", "mujer"]) -> Script {
        Script(
            id: id,
            title: title,
            language: "es-ES",
            roles: roleIds.map { Role(id: $0, name: $0.capitalized) },
            lines: (0..<lineCount).map { i in
                ScriptLine(id: "l\(i + 1)", roleId: roleIds[i % roleIds.count], text: "\(title) línea \(i + 1)", order: i)
            },
            userRoleId: roleIds[0]
        )
    }
}

@MainActor
final class SwiftDataScriptRepositoryTests: XCTestCase {

    private var container: ModelContainer!
    private var repository: SwiftDataScriptRepository!

    override func setUp() async throws {
        container = try PersistenceStack.makeContainer(inMemory: true)
        repository = SwiftDataScriptRepository(container: container)
    }

    override func tearDown() async throws {
        repository = nil
        container = nil
    }

    private func count<T: PersistentModel>(_ type: T.Type) throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<T>())
    }

    // MARK: - Ids unique per script, not globally

    func test_twoScriptsCanShareRoleAndLineIds() async throws {
        try await repository.save(Fixtures.script(id: "a", title: "Uno"))
        try await repository.save(Fixtures.script(id: "b", title: "Dos"))

        let a = try await repository.loadScript(id: "a")
        let b = try await repository.loadScript(id: "b")
        XCTAssertEqual(a.lines.map(\.id), ["l1", "l2", "l3"])
        XCTAssertEqual(b.lines.map(\.id), ["l1", "l2", "l3"])
        XCTAssertEqual(a.lines.first?.text, "Uno línea 1")
        XCTAssertEqual(b.lines.first?.text, "Dos línea 1")
        XCTAssertEqual(a.roles.map(\.id), ["marido", "mujer"])
        XCTAssertEqual(b.roles.map(\.id), ["marido", "mujer"])
        XCTAssertEqual(try count(PersistedScriptLine.self), 6)
    }

    // MARK: - In-place saves

    func test_editingOneLine_updatesOnlyThatRecord() async throws {
        let original = Fixtures.script(id: "big", title: "Grande", lineCount: 66, roleIds: ["marido", "mujer", "amante"])
        try await repository.save(original)
        let before = try container.mainContext.fetch(FetchDescriptor<PersistedScriptLine>())
        let idsBefore = Set(before.map(\.persistentModelID))
        let rolesBefore = Set(try container.mainContext.fetch(FetchDescriptor<PersistedRole>()).map(\.persistentModelID))

        var lines = original.lines
        lines[10] = ScriptLine(id: lines[10].id, roleId: lines[10].roleId, text: "Texto nuevo", order: lines[10].order)
        try await repository.save(Script(id: original.id, title: original.title, language: original.language,
                                         roles: original.roles, lines: lines, userRoleId: original.userRoleId))

        let after = try container.mainContext.fetch(FetchDescriptor<PersistedScriptLine>())
        XCTAssertEqual(Set(after.map(\.persistentModelID)), idsBefore, "No line record may be recreated")
        XCTAssertEqual(Set(try container.mainContext.fetch(FetchDescriptor<PersistedRole>()).map(\.persistentModelID)),
                       rolesBefore, "No role record may be recreated")
        XCTAssertEqual(after.filter { $0.text == "Texto nuevo" }.count, 1)
        let reloaded = try await repository.loadScript(id: "big")
        XCTAssertEqual(reloaded.lines[10].text, "Texto nuevo")
        XCTAssertEqual(reloaded.lines.count, 66)
    }

    func test_savingRemovesDeletedChildrenAndInsertsNewOnes() async throws {
        let original = Fixtures.script(id: "s", title: "S", lineCount: 3)
        try await repository.save(original)

        let newLine = ScriptLine(id: "nueva", roleId: "mujer", text: "Añadida", order: 5)
        try await repository.save(Script(id: "s", title: "S", language: "es-ES",
                                         roles: [Role(id: "mujer", name: "Mujer")],
                                         lines: [original.lines[1], newLine], userRoleId: "mujer"))

        let reloaded = try await repository.loadScript(id: "s")
        XCTAssertEqual(reloaded.lines.map(\.id), ["l2", "nueva"])
        XCTAssertEqual(reloaded.roles.map(\.id), ["mujer"])
        XCTAssertEqual(try count(PersistedScriptLine.self), 2, "Removed lines must be deleted, not orphaned")
        XCTAssertEqual(try count(PersistedRole.self), 1)
    }

    func test_rolesKeepTheirOrder() async throws {
        let roles = ["mujer", "marido", "amante"]
        try await repository.save(Fixtures.script(id: "r", title: "R", roleIds: roles))
        let summary = try await repository.availableScripts().first
        XCTAssertEqual(summary?.roles.map(\.id), roles)
        let loaded = try await repository.loadScript(id: "r")
        XCTAssertEqual(loaded.roles.map(\.id), roles)
    }

    func test_saveSetsTimestamps() async throws {
        try await repository.save(Fixtures.script(id: "t", title: "T"))
        let stored = try XCTUnwrap(try container.mainContext.fetch(FetchDescriptor<PersistedScript>()).first)
        XCTAssertGreaterThan(stored.createdAt, .distantPast)
        let firstUpdate = stored.updatedAt
        try await Task.sleep(for: .milliseconds(10))
        try await repository.save(Fixtures.script(id: "t", title: "T2"))
        XCTAssertGreaterThan(stored.updatedAt, firstUpdate)
    }

    func test_deleteRemovesScriptAndChildren() async throws {
        try await repository.save(Fixtures.script(id: "d", title: "D"))
        try await repository.delete(id: "d")
        XCTAssertEqual(try count(PersistedScript.self), 0)
        XCTAssertEqual(try count(PersistedRole.self), 0)
        XCTAssertEqual(try count(PersistedScriptLine.self), 0)
    }

    // MARK: - Seeding

    private var samples: StubScriptSource {
        StubScriptSource(scripts: [
            Fixtures.script(id: "script-first-sample-001", title: "Quijote", lineCount: 4, roleIds: ["quijote", "sancho"]),
            Fixtures.script(id: "script-second-sample-001", title: "Cuestión", lineCount: 66, roleIds: ["marido", "mujer", "amante"])
        ])
    }

    func test_seedingTwice_neverDuplicatesSamples() async throws {
        try await repository.seedSamples(from: samples)
        try await repository.seedSamples(from: samples)

        let summaries = try await repository.availableScripts()
        XCTAssertEqual(summaries.count, 2)
        XCTAssertEqual(try count(PersistedScriptLine.self), 70)
        let quijote = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(quijote.lines.count, 4, "Both samples keep their own l1…l4")
        let stored = try container.mainContext.fetch(FetchDescriptor<PersistedScript>())
        XCTAssertTrue(stored.allSatisfy(\.isSample))
    }

    func test_seeding_repairsSampleThatLostItsLines() async throws {
        // The pre-T0 damage: the Quijote sample exists but has no lines.
        try await repository.save(Script(id: "script-first-sample-001", title: "Quijote", language: "es-ES",
                                         roles: [Role(id: "quijote", name: "Quijote")], lines: [], userRoleId: "quijote"))

        try await repository.seedSamples(from: samples)

        let quijote = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(quijote.lines.count, 4)
        XCTAssertEqual(quijote.roles.map(\.id), ["quijote", "sancho"])
    }

    func test_seeding_leavesUserEditsToSamplesAlone() async throws {
        try await repository.seedSamples(from: samples)
        var edited = try await repository.loadScript(id: "script-first-sample-001")
        edited = Script(id: edited.id, title: "Mi Quijote", language: edited.language, roles: edited.roles,
                        lines: Array(edited.lines.prefix(2)), userRoleId: edited.userRoleId)
        try await repository.save(edited)

        try await repository.seedSamples(from: samples)

        let reloaded = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(reloaded.title, "Mi Quijote")
        XCTAssertEqual(reloaded.lines.count, 2)
    }

    // MARK: - Sample corrections

    /// Saves the Quijote sample as an older build stored it, with line l2
    /// holding `oldL2`, then marks it as a sample.
    private func storeOldQuijote(l2 oldL2: String) async throws {
        try await repository.seedSamples(from: samples, corrections: [:])
        let old = try await repository.loadScript(id: "script-first-sample-001")
        let lines = old.lines.map { line in
            line.id == "l2" ? ScriptLine(id: "l2", roleId: line.roleId, text: oldL2, order: line.order) : line
        }
        try await repository.save(Script(id: old.id, title: old.title, language: old.language,
                                         roles: old.roles, lines: lines, userRoleId: old.userRoleId))
    }

    private let corrections: SampleCorrections.Table = [
        "script-first-sample-001": ["l2": ["Texto antiguo — dijo Sancho."]]
    ]

    func test_seeding_correctsSampleLineStillHoldingTheOldText() async throws {
        try await storeOldQuijote(l2: "Texto antiguo — dijo Sancho.")

        try await repository.seedSamples(from: samples, corrections: corrections)

        let quijote = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(quijote.lines.first { $0.id == "l2" }?.text, "Quijote línea 2",
                       "The bundled text replaces the old one")
        XCTAssertEqual(quijote.lines.count, 4)
        XCTAssertEqual(try count(PersistedScriptLine.self), 70, "Only the text changes")
    }

    func test_seeding_leavesALineTheUserEditedAlone() async throws {
        try await storeOldQuijote(l2: "Mi propia versión")

        try await repository.seedSamples(from: samples, corrections: corrections)

        let quijote = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(quijote.lines.first { $0.id == "l2" }?.text, "Mi propia versión")
    }

    func test_seeding_deletesRetiredSamples() async throws {
        try await repository.seedSamples(from: samples, retiredSampleIDs: [])
        try await repository.save(Fixtures.script(id: "mine", title: "Mío"))

        try await repository.seedSamples(
            from: StubScriptSource(scripts: [samples.scripts[0]]),
            retiredSampleIDs: ["script-second-sample-001"]
        )

        let ids = try await repository.availableScripts().map(\.id).sorted()
        XCTAssertEqual(ids, ["mine", "script-first-sample-001"])
        XCTAssertEqual(try count(PersistedScriptLine.self), 4 + 3, "The retired sample's lines go too")
    }

    func test_seeding_neverDeletesAUserScriptSharingARetiredId() async throws {
        try await repository.save(Fixtures.script(id: "script-second-sample-001", title: "Mío"))

        try await repository.seedSamples(
            from: StubScriptSource(scripts: [samples.scripts[0]]),
            retiredSampleIDs: ["script-second-sample-001"]
        )

        let mine = try await repository.loadScript(id: "script-second-sample-001")
        XCTAssertEqual(mine.title, "Mío", "Only stored samples are retired")
    }

    /// The bundle no longer ships a retired sample.
    func test_bundledSamples_includeNoRetiredSample() async throws {
        let ids = try await BundleScriptRepository().availableScripts().map(\.id)
        XCTAssertFalse(ids.isEmpty)
        XCTAssertTrue(SampleCorrections.retiredSampleIDs.isDisjoint(with: ids))
    }

    /// The bundled scene is well formed and has what the sample is meant to
    /// show: several characters, a narrator the app can voice, and small
    /// parts with long gaps between their lines (for "Ir a mi siguiente
    /// intervención").
    func test_bundledSample_isAWellFormedMultiCharacterScene() async throws {
        let bundle = BundleScriptRepository()
        let summaries = try await bundle.availableScripts()
        XCTAssertEqual(summaries.map(\.id), ["script-quijote-molinos-001"])
        let script = try await bundle.loadScript(id: "script-quijote-molinos-001")

        XCTAssertEqual(Set(script.lines.map(\.id)).count, script.lines.count, "Line ids are unique")
        XCTAssertEqual(script.orderedLines.map(\.order), Array(0..<script.lines.count), "Orders are contiguous")
        let roleIds = Set(script.roles.map(\.id))
        XCTAssertTrue(script.lines.allSatisfy { roleIds.contains($0.roleId) }, "Every line has a known role")
        XCTAssertTrue(roleIds.contains(script.userRoleId))
        XCTAssertTrue(roleIds.isSubset(of: Set(script.lines.map(\.roleId))), "Every role speaks")
        XCTAssertGreaterThanOrEqual(script.roles.count, 5)
        XCTAssertTrue(roleIds.contains("narrador"))

        // Playing the friar, the jump from line 1 skips most of the scene.
        let asFriar = Script(id: script.id, title: script.title, language: script.language,
                             roles: script.roles, lines: script.lines, userRoleId: "fraile")
        guard case let .cue(_, skipped) = asFriar.jumpToNextUserLine(from: asFriar.orderedLines[0]) else {
            return XCTFail("Expected a jump to the friar's cue")
        }
        XCTAssertGreaterThanOrEqual(skipped.count, 10)
    }

    /// The real correction table matches the bundled Quijote: its old texts
    /// are gone from the JSON, and no sample line reads narration aloud.
    func test_bundledSamples_haveNoNarrationInDialogue() async throws {
        let bundle = BundleScriptRepository()
        for summary in try await bundle.availableScripts() {
            let script = try await bundle.loadScript(id: summary.id)
            for line in script.lines {
                XCTAssertFalse(line.text.range(of: #"[—–-]\s*dij(o|e|eron)\b"#, options: .regularExpression) != nil,
                               "\(script.id)/\(line.id) reads narration aloud: \(line.text)")
                let olds = SampleCorrections.all[script.id]?[line.id] ?? []
                XCTAssertFalse(olds.contains(line.text), "\(script.id)/\(line.id) still has a corrected text")
            }
        }
    }

    func test_seeding_removesDuplicateCopies() async throws {
        // Simulate a second copy arriving (e.g. from another device).
        try await repository.seedSamples(from: samples)
        let context = container.mainContext
        let copy = PersistedScript(id: "script-first-sample-001", title: "Copia vacía", language: "es-ES", userRoleId: "quijote")
        context.insert(copy)
        try context.save()
        XCTAssertEqual(try count(PersistedScript.self), 3)

        try await repository.seedSamples(from: samples)

        XCTAssertEqual(try count(PersistedScript.self), 2)
        let quijote = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(quijote.title, "Quijote", "The complete copy survives")
    }

    // MARK: - Change notifications

    func test_changesEmitsAfterSaveAndDelete() async throws {
        var iterator = repository.changes().makeAsyncIterator()
        try await repository.save(Fixtures.script(id: "c", title: "C"))
        let afterSave: Void? = await iterator.next()
        XCTAssertNotNil(afterSave)
        try await repository.delete(id: "c")
        let afterDelete: Void? = await iterator.next()
        XCTAssertNotNil(afterDelete)
    }
}
