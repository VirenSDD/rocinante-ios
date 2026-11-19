//
//  PersistenceStack.swift
//  rocinante
//
//  Builds the SwiftData container in one place, with an explicit
//  configuration. iCloud sync is OFF: enabling it later means changing
//  `cloudKitDatabase` here (plus the iCloud entitlement), nothing else.
//

import Foundation
import SwiftData

enum PersistenceStack {

    static var schema: Schema { Schema(versionedSchema: SchemaV2.self) }

    /// - Parameters:
    ///   - url: store location; `nil` uses SwiftData's default store, which
    ///     is where builds before T0 kept their data.
    ///   - inMemory: for tests and previews.
    static func makeContainer(url: URL? = nil, inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            )
        } else if let url {
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }
        return try ModelContainer(
            for: schema,
            migrationPlan: RocinanteMigrationPlan.self,
            configurations: [configuration]
        )
    }

    /// Location of the default store (same as before T0).
    static var defaultStoreURL: URL {
        ModelConfiguration(schema: schema, cloudKitDatabase: .none).url
    }

    /// Deletes the default store and its side files. Only called after the
    /// user explicitly confirms on the store-error screen.
    static func deleteDefaultStore() throws {
        let fm = FileManager.default
        let base = defaultStoreURL
        for suffix in ["", "-shm", "-wal"] {
            let file = URL(fileURLWithPath: base.path + suffix)
            if fm.fileExists(atPath: file.path) { try fm.removeItem(at: file) }
        }
    }
}
