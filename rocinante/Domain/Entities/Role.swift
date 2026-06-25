//
//  Role.swift
//  rocinante
//
//  Domain entity representing a character/role in a script.
//  Identity is given by `id` (stable across rehearsal sessions).
//

import Foundation

public struct Role: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}
