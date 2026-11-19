//
//  ScriptJumpTests.swift
//  rocinanteTests
//
//  Where "Ir a mi siguiente intervención" lands (T23).
//

import XCTest
@testable import rocinante

final class ScriptJumpTests: XCTestCase {

    /// Builds a script from a compact pattern: "u" is a user line, "a" an
    /// app line. Line ids are "0", "1", … in order.
    private func script(_ pattern: String) -> Script {
        let lines = pattern.enumerated().map { index, kind in
            ScriptLine(
                id: "\(index)",
                roleId: kind == "u" ? "me" : "other",
                text: "Línea \(index)",
                order: index
            )
        }
        return Script(
            id: "s",
            title: "Test",
            language: "es-ES",
            roles: [Role(id: "me", name: "Yo"), Role(id: "other", name: "Otro")],
            lines: lines,
            userRoleId: "me"
        )
    }

    private func ids(_ lines: [ScriptLine]) -> [String] { lines.map(\.id) }

    func test_userLineFarAway_landsOnCueAndSkipsTheRest() {
        let s = script("aaaaau")

        guard case let .cue(cue, skipped) = s.jumpToNextUserLine(from: s.lines[0]) else {
            return XCTFail("Expected a jump to the cue")
        }
        XCTAssertEqual(cue.id, "4", "Lands on the line right before the user's")
        XCTAssertEqual(ids(skipped), ["0", "1", "2", "3"])
    }

    func test_fromTheMiddle_skipsOnlyFromTheCurrentLine() {
        let s = script("uaaaau")

        guard case let .cue(cue, skipped) = s.jumpToNextUserLine(from: s.lines[2]) else {
            return XCTFail("Expected a jump to the cue")
        }
        XCTAssertEqual(cue.id, "4")
        XCTAssertEqual(ids(skipped), ["2", "3"])
    }

    func test_userLineImmediatelyNext_noJump() {
        let s = script("au")
        XCTAssertNil(s.jumpToNextUserLine(from: s.lines[0]),
                     "The current line already is the cue")
    }

    func test_userLineTwoAhead_skipsOneLine() {
        let s = script("aau")

        guard case let .cue(cue, skipped) = s.jumpToNextUserLine(from: s.lines[0]) else {
            return XCTFail("Expected a jump to the cue")
        }
        XCTAssertEqual(cue.id, "1")
        XCTAssertEqual(ids(skipped), ["0"])
    }

    func test_noUserLinesLeft_endsTheRehearsal() {
        let s = script("uaaa")
        XCTAssertEqual(s.jumpToNextUserLine(from: s.lines[1]),
                       .end(skipped: Array(s.lines[1...])))
    }

    func test_lastLineIsNotTheUsers_endsTheRehearsal() {
        let s = script("ua")
        XCTAssertEqual(s.jumpToNextUserLine(from: s.lines[1]),
                       .end(skipped: [s.lines[1]]))
    }

    func test_onAUserLine_noJump() {
        let s = script("uaau")
        XCTAssertNil(s.jumpToNextUserLine(from: s.lines[0]))
        XCTAssertNil(s.jumpToNextUserLine(from: s.lines[3]))
    }

    /// A user line at index 0 has no cue before it; the rehearsal starts on
    /// it, so there is never anything to jump to it from.
    func test_userLineAtIndexZero_noCueAndNoJump() {
        let s = script("uau")
        XCTAssertNil(s.jumpToNextUserLine(from: s.lines[0]))
        XCTAssertNil(s.jumpToNextUserLine(from: s.lines[1]),
                     "Line 1 is already the cue for line 2")
    }

    func test_lineNotInScript_noJump() {
        let s = script("aau")
        let stranger = ScriptLine(id: "x", roleId: "other", text: "?", order: 99)
        XCTAssertNil(s.jumpToNextUserLine(from: stranger))
    }
}
