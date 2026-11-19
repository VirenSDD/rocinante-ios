//
//  SchemaV1.swift
//  rocinante
//
//  Frozen copy of the models shipped before T0 (unversioned at the time).
//  Do not edit: SwiftData identifies this version by the exact shape of
//  these models, so any change would stop old stores from migrating.
//

import Foundation
import SwiftData

enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [PersistedScript.self, PersistedRole.self, PersistedScriptLine.self]
    }

    @Model
    final class PersistedScript {
        @Attribute(.unique) var id: String
        var title: String
        var language: String
        var userRoleId: String

        @Relationship(deleteRule: .cascade, inverse: \PersistedRole.script)
        var roles: [PersistedRole] = []

        @Relationship(deleteRule: .cascade, inverse: \PersistedScriptLine.script)
        var lines: [PersistedScriptLine] = []

        init(id: String, title: String, language: String, userRoleId: String) {
            self.id = id
            self.title = title
            self.language = language
            self.userRoleId = userRoleId
        }
    }

    @Model
    final class PersistedRole {
        @Attribute(.unique) var id: String
        var name: String
        var script: PersistedScript?

        init(id: String, name: String) {
            self.id = id
            self.name = name
        }
    }

    @Model
    final class PersistedScriptLine {
        @Attribute(.unique) var id: String
        var roleId: String
        var text: String
        var order: Int
        var script: PersistedScript?

        init(id: String, roleId: String, text: String, order: Int) {
            self.id = id
            self.roleId = roleId
            self.text = text
            self.order = order
        }
    }
}
