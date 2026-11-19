//
//  SchemaV2.swift
//  rocinante
//
//  Current, iCloud-ready models (T0). They follow the SwiftData + CloudKit
//  rules so enabling sync later is a configuration change:
//    - no `@Attribute(.unique)`: uniqueness is enforced in code
//      (UUIDs for new records, upsert by id, `ScriptDeduplicator`);
//    - every stored property has a default value;
//    - relationships are optional;
//    - delete rules are `.cascade` (allowed), never `.deny`.
//  Role and line ids only need to be unique *within their script*, and are
//  always looked up through the parent script.
//
//  Optionals and defaults stay here; `SwiftDataScriptRepository` maps them
//  to the non-optional domain types.
//
//  Changing these models? Add `SchemaV3` and a migration stage instead.
//

import Foundation
import SwiftData

enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [PersistedScript.self, PersistedRole.self, PersistedScriptLine.self]
    }

    @Model
    final class PersistedScript {
        var id: String = ""
        var title: String = ""
        var language: String = "es-ES"
        var userRoleId: String = ""
        /// When the script was first stored. `distantPast` for scripts
        /// migrated from V1, whose creation date is unknown.
        var createdAt: Date = Date.distantPast
        /// Last time the script was saved. Used to pick the survivor when
        /// de-duplicating, and for "last edited" in the UI.
        var updatedAt: Date = Date.distantPast
        /// `true` for the scripts bundled with the app, so seeding never
        /// duplicates them and a future sync can decide whether they sync.
        var isSample: Bool = false

        /// Deleting a script cascades: its roles and lines are wiped with it.
        @Relationship(deleteRule: .cascade, inverse: \PersistedRole.script)
        var roles: [PersistedRole]? = []

        @Relationship(deleteRule: .cascade, inverse: \PersistedScriptLine.script)
        var lines: [PersistedScriptLine]? = []

        init(id: String, title: String, language: String, userRoleId: String) {
            self.id = id
            self.title = title
            self.language = language
            self.userRoleId = userRoleId
        }
    }

    @Model
    final class PersistedRole {
        var id: String = ""
        var name: String = ""
        /// Position in the script's cast list. V1 had no order, so SwiftData
        /// returned roles in arbitrary order; migrated roles start at 0 and
        /// fall back to name order until the script is saved again.
        var order: Int = 0
        var script: PersistedScript?

        init(id: String, name: String, order: Int) {
            self.id = id
            self.name = name
            self.order = order
        }
    }

    @Model
    final class PersistedScriptLine {
        var id: String = ""
        var roleId: String = ""
        var text: String = ""
        var order: Int = 0
        var script: PersistedScript?

        init(id: String, roleId: String, text: String, order: Int) {
            self.id = id
            self.roleId = roleId
            self.text = text
            self.order = order
        }
    }
}

// The rest of the app always talks about the current version.
typealias PersistedScript = SchemaV2.PersistedScript
typealias PersistedRole = SchemaV2.PersistedRole
typealias PersistedScriptLine = SchemaV2.PersistedScriptLine
