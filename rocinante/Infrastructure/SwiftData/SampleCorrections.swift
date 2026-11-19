//
//  SampleCorrections.swift
//  rocinante
//
//  Fixes to the bundled sample scripts that must also reach installs that
//  already saved the old text. Seeding only touches a line whose stored
//  text is exactly one of its previous versions, so user edits are kept.
//

import Foundation

public nonisolated enum SampleCorrections {

    /// Previous texts of sample lines: script id → line id → old texts.
    /// The current text always comes from the bundled JSON.
    public typealias Table = [String: [String: Set<String>]]

    public static let all: Table = [
        "script-quijote-001": [
            // The narration ("dijo Sancho Panza") was read aloud as dialogue.
            "l2": ["¿Qué gigantes? — dijo Sancho Panza."]
        ]
    ]
}
