//
//  PersistedScript.swift
//  rocinante
//
//  SwiftData model classes that back the on-device catalog.
//  Kept intentionally separate from the pure-domain `Script`/`Role`/
//  `ScriptLine` types — persistence details do not leak into the domain.
//  Mapping happens inside `SwiftDataScriptRepository`.
//

import Foundation
import SwiftData

@Model
public final class PersistedScript {

    @Attribute(.unique) public var id: String
    public var title: String
    public var language: String
    public var userRoleId: String

    /// Deleting a script cascades: its roles and lines are wiped with it.
    @Relationship(deleteRule: .cascade, inverse: \PersistedRole.script)
    public var roles: [PersistedRole] = []

    @Relationship(deleteRule: .cascade, inverse: \PersistedScriptLine.script)
    public var lines: [PersistedScriptLine] = []

    public init(
        id: String,
        title: String,
        language: String,
        userRoleId: String
    ) {
        self.id = id
        self.title = title
        self.language = language
        self.userRoleId = userRoleId
    }
}

@Model
public final class PersistedRole {

    @Attribute(.unique) public var id: String
    public var name: String
    public var script: PersistedScript?

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

@Model
public final class PersistedScriptLine {

    @Attribute(.unique) public var id: String
    public var roleId: String
    public var text: String
    public var order: Int
    public var script: PersistedScript?

    public init(id: String, roleId: String, text: String, order: Int) {
        self.id = id
        self.roleId = roleId
        self.text = text
        self.order = order
    }
}
