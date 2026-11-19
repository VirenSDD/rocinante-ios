//
//  RocinanteMigrationPlan.swift
//  rocinante
//
//  Ordered list of schema versions and how to move between them.
//
//  V1 → V2 is lightweight: it drops unique constraints, makes relationships
//  optional and adds defaulted attributes, all of which SwiftData migrates
//  automatically. Data damaged by V1's global unique ids (bundled scripts
//  that shared line ids like "l1") is repaired after launch by
//  `SwiftDataScriptRepository.seedSamples(from:)`, not here.
//

import SwiftData

enum RocinanteMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)]
    }
}
