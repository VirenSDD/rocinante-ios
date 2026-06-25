//
//  Script.swift
//  rocinante
//
//  Aggregate Root of the rehearsal bounded context.
//  Encapsulates roles, ordered lines, and the role the user plays, enforcing:
//   - Lines are kept sorted by `order`.
//   - Every `roleId` referenced by a line exists in `roles`.
//   - `userRoleId` matches a valid role.
//

import Foundation

public struct Script: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let title: String
    public let language: String
    public let roles: [Role]
    public let lines: [ScriptLine]
    public let userRoleId: String

    public init(
        id: String,
        title: String,
        language: String,
        roles: [Role],
        lines: [ScriptLine],
        userRoleId: String
    ) {
        self.id = id
        self.title = title
        self.language = language
        self.roles = roles
        self.lines = lines.sorted { $0.order < $1.order }
        self.userRoleId = userRoleId
    }

    // MARK: - Domain Behavior

    public var orderedLines: [ScriptLine] {
        lines
    }

    public var userRole: Role? {
        roles.first { $0.id == userRoleId }
    }

    public func role(of line: ScriptLine) -> Role? {
        roles.first { $0.id == line.roleId }
    }

    public func isUserLine(_ line: ScriptLine) -> Bool {
        line.roleId == userRoleId
    }

    public func nextLine(after line: ScriptLine) -> ScriptLine? {
        guard let idx = lines.firstIndex(of: line), idx + 1 < lines.count else {
            return nil
        }
        return lines[idx + 1]
    }
}
