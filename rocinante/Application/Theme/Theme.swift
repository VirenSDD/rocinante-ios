//
//  Theme.swift
//  rocinante
//
//  The visual tokens of the theatre look (spec section 3, task T1) in one
//  place. Colours live in the asset catalog, each with dark and Increase
//  Contrast variants where they apply.
//
//  The catalog keeps the system's light and dark "lobby" look; the dark
//  stage (`stageBackground`, curtains, spotlight) is for the rehearsal
//  screen and arrives with T2 and T3.
//
//  Contrast (WCAG):
//    accent text        ≥ 6.4:1 light, ≥ 5.0:1 dark, on the app's backgrounds
//    white on accentFill  9.0:1 light, 5.3:1 dark
//    stageText on stageBackground          16.7:1
//    past lines (stageText at 60 %)         6.4:1  (45 % would be 4.0:1)
//    curtainTrim on stageBackground          8.1:1
//    white on stageSurface                  15.1:1
//    secondaryText (dark) on stageSurface    7.6:1
//

import SwiftUI

enum Theme {

    // MARK: Lobby (system light and dark)

    /// Links and tinted text. Same colour as the app's `AccentColor`.
    static let accent = Color.accentColor
    /// Fill behind white text: prominent buttons and the user's bubbles.
    static let accentFill = Color(.accentFill)
    /// Supporting text, instead of `.secondary` (which falls short of 4.5:1).
    static let secondaryText = Color(.secondaryText)

    // MARK: Stage (always dark)

    static let stageBackground = Color(.stageBackground)
    /// Script text on the stage.
    static let stageText = Color(.stageText)
    /// Solid surface on the stage for other characters' lines and small
    /// capsules: the system's see-through fill over `stageBackground`,
    /// made opaque so contrast is the same over any part of the backdrop.
    static let stageSurface = Color(.stageSurface)
    /// Velvet, lit (`curtain`) and in the folds (`curtainDeep`).
    static let curtain = Color(.curtain)
    static let curtainDeep = Color(.curtainDeep)
    /// Tassels, borders and ornaments.
    static let curtainTrim = Color(.curtainTrim)
    /// Warm light, to be used at about 25–35 % opacity.
    static let spotlight = Color(.spotlight)
    /// Opacity of lines already spoken.
    static let pastLineOpacity: Double = 0.6

    // MARK: Type

    /// Script lines: serif (New York), following Dynamic Type.
    static func scriptFont(_ style: Font.TextStyle = .body) -> Font {
        .system(style, design: .serif)
    }
}

extension View {

    /// The style of a line of the script: serif, with a little extra
    /// leading so long speeches stay easy to follow.
    func scriptText(_ style: Font.TextStyle = .body) -> some View {
        font(Theme.scriptFont(style))
            .lineSpacing(2)
    }
}

#Preview("Theme") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            Text("Vestíbulo")
                .font(.headline)
            HStack {
                Text("Enlace").foregroundStyle(Theme.accent)
                Text("Texto secundario").foregroundStyle(Theme.secondaryText)
            }
            Button("Botón principal") {}
                .buttonStyle(.borderedProminent)
                .tint(Theme.accentFill)

            Text("Escenario")
                .font(.headline)
            VStack(alignment: .leading, spacing: 12) {
                Text("En un lugar de la Mancha, de cuyo nombre no quiero acordarme…")
                    .scriptText()
                    .foregroundStyle(Theme.stageText)
                Text("Línea ya dicha")
                    .scriptText()
                    .foregroundStyle(Theme.stageText.opacity(Theme.pastLineOpacity))
                HStack(spacing: 8) {
                    ForEach(
                        [Theme.curtain, Theme.curtainDeep, Theme.curtainTrim, Theme.spotlight],
                        id: \.self
                    ) { colour in
                        RoundedRectangle(cornerRadius: 6).fill(colour).frame(width: 44, height: 44)
                    }
                }
            }
            .padding()
            .background(Theme.stageBackground, in: RoundedRectangle(cornerRadius: 16))
        }
        .padding()
    }
}
