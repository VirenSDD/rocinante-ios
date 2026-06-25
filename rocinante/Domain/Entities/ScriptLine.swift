//
//  ScriptLine.swift
//  rocinante
//
//  Domain entity representing a single line of dialogue within a script.
//  `order` defines rehearsal sequence; `roleId` references the speaker.
//

import Foundation

public struct ScriptLine: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let roleId: String
    public let text: String
    public let order: Int

    public init(id: String, roleId: String, text: String, order: Int) {
        self.id = id
        self.roleId = roleId
        self.text = text
        self.order = order
    }
}
