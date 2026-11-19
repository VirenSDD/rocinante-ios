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

    // MARK: - Jump to my next line (T23)

    /// Where "Ir a mi siguiente intervención" lands from a given line.
    public enum JumpTarget: Equatable, Sendable {
        /// Land on `cue`, the line right before the user's next line, so the
        /// user hears their cue and then speaks. `skipped` are the lines
        /// passed over, in order (the line jumped from included).
        case cue(ScriptLine, skipped: [ScriptLine])
        /// The user has no lines left: the rehearsal ends. `skipped` holds
        /// every remaining line, the line jumped from included.
        case end(skipped: [ScriptLine])
    }

    /// Computes the jump from `line`, or `nil` when there's nothing to jump:
    /// `line` is the user's own, isn't in the script, or is already the cue
    /// for the user's next line.
    public func jumpToNextUserLine(from line: ScriptLine) -> JumpTarget? {
        guard let index = lines.firstIndex(of: line), !isUserLine(line) else {
            return nil
        }
        guard let userIndex = lines[(index + 1)...].firstIndex(where: isUserLine) else {
            return .end(skipped: Array(lines[index...]))
        }
        // `line` isn't the user's, so the next user line comes after it and
        // the cue (the line before it) is `line` itself or later.
        let cueIndex = userIndex - 1
        guard cueIndex > index else { return nil }
        return .cue(lines[cueIndex], skipped: Array(lines[index..<cueIndex]))
    }
}
