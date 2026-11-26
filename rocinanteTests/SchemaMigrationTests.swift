//
//  SchemaMigrationTests.swift
//  rocinanteTests
//
//  Upgrading a store written by the pre-T0 build (SchemaV1) must keep every
//  user script, and the launch-time sample pass must repair the damage V1's
//  global unique ids caused. Also checks the V2 models against the
//  SwiftData + CloudKit rules.
//

import XCTest
import SwiftData
@testable import rocinante

@MainActor
final class SchemaMigrationTests: XCTestCase {

    private var storeURL: URL!

    override func setUp() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        storeURL = dir.appendingPathComponent("v1.store")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    /// Writes a V1 store like the one on real devices: a user script with
    /// UUID ids, the Cuestión sample, and the Quijote sample whose lines
    /// were taken over by Cuestión's identical "l1"… ids.
    private func writeV1Store() throws {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        let context = ModelContext(container)

        let user = SchemaV1.PersistedScript(id: "user-uuid-1", title: "Mi obra", language: "es-ES", userRoleId: "r-1")
        context.insert(user)
        user.roles = [SchemaV1.PersistedRole(id: "r-1", name: "Hamlet"), SchemaV1.PersistedRole(id: "r-2", name: "Ofelia")]
        user.lines = (0..<5).map { SchemaV1.PersistedScriptLine(id: "u-l\($0)", roleId: $0 % 2 == 0 ? "r-1" : "r-2", text: "Verso \($0)", order: $0) }

        let quijote = SchemaV1.PersistedScript(id: "script-first-sample-001", title: "Quijote", language: "es-ES", userRoleId: "quijote")
        context.insert(quijote)
        quijote.roles = [SchemaV1.PersistedRole(id: "quijote", name: "Don Quijote"), SchemaV1.PersistedRole(id: "sancho", name: "Sancho")]

        let cuestion = SchemaV1.PersistedScript(id: "script-second-sample-001", title: "Cuestión", language: "es-ES", userRoleId: "marido")
        context.insert(cuestion)
        cuestion.roles = [SchemaV1.PersistedRole(id: "marido", name: "Marido")]
        cuestion.lines = (1...6).map { SchemaV1.PersistedScriptLine(id: "l\($0)", roleId: "marido", text: "Cuestión \($0)", order: $0 - 1) }

        try context.save()
    }

    func test_upgradeFromV1_keepsUserScriptsAndRepairsSamples() async throws {
        try writeV1Store()

        let container = try PersistenceStack.makeContainer(url: storeURL)
        let repository = SwiftDataScriptRepository(container: container)

        // User data survives untouched.
        let mine = try await repository.loadScript(id: "user-uuid-1")
        XCTAssertEqual(mine.title, "Mi obra")
        XCTAssertEqual(Set(mine.roles.map(\.name)), ["Hamlet", "Ofelia"])
        XCTAssertEqual(mine.lines.map(\.text), (0..<5).map { "Verso \($0)" })

        // Before the sample pass, Quijote is still damaged.
        let damaged = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertTrue(damaged.lines.isEmpty)

        let source = StubScriptSource(scripts: [
            Fixtures.script(id: "script-first-sample-001", title: "Quijote", lineCount: 4, roleIds: ["quijote", "sancho"]),
            Fixtures.script(id: "script-second-sample-001", title: "Cuestión", lineCount: 6, roleIds: ["marido"])
        ])
        try await repository.seedSamples(from: source)

        let quijote = try await repository.loadScript(id: "script-first-sample-001")
        XCTAssertEqual(quijote.lines.map(\.id), ["l1", "l2", "l3", "l4"])
        let cuestion = try await repository.loadScript(id: "script-second-sample-001")
        XCTAssertEqual(cuestion.lines.map(\.text), (1...6).map { "Cuestión \($0)" }, "Cuestión keeps its stored lines")
        let all = try await repository.availableScripts()
        XCTAssertEqual(all.count, 3)
    }

    // MARK: - CloudKit compatibility

    func test_currentModels_followCloudKitRules() {
        for entity in PersistenceStack.schema.entities {
            for attribute in entity.attributes {
                XCTAssertFalse(attribute.isUnique, "\(entity.name).\(attribute.name) must not be unique")
                XCTAssertTrue(attribute.isOptional || attribute.defaultValue != nil,
                              "\(entity.name).\(attribute.name) needs a default value or must be optional")
            }
            for relationship in entity.relationships {
                XCTAssertTrue(relationship.isOptional, "\(entity.name).\(relationship.name) must be optional")
                XCTAssertNotEqual(relationship.deleteRule, .deny, "\(entity.name).\(relationship.name) must not use .deny")
            }
        }
    }
}
