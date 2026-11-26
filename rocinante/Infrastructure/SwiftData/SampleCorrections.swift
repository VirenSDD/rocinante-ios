//
//  SampleCorrections.swift
//  rocinante
//
//  Fixes to the bundled sample scripts that must also reach installs that
//  already saved them:
//   - corrected lines: seeding only touches a line whose stored text is
//     exactly one of its previous versions, so user edits are kept;
//   - retired samples: removed from stores that still hold them.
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

    /// Samples no longer bundled. Seeding deletes their stored copies.
    public static let retiredSampleIDs: Set<String> = [
        // "Una cuestión de honor": a modern play, likely under copyright (R4).
        "script-cuestion-honor-001"
    ]
}
