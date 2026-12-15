<p align="center"><img src="docs/icon.png" width="128" alt="Rocinante icon"></p>

# Rocinante

An iPhone and iPad app for actors to rehearse their lines. Pick a script and
the character you play: Rocinante reads everyone else's lines aloud and listens
to yours, checking them as you go. Everything happens on the device.

The app is in Spanish. It ships with an adapted scene from *Don Quijote*
(part I, chapter VIII, public domain; adapted to modern spelling, with some
invented lines for the lady in the coach).

## Features

- **Your character, your turn.** Other characters' lines are spoken with the
  system voices; on your lines the microphone listens and compares what you
  say with the script (word matching, tolerant of small slips).
- **Small roles welcome.** "Saltar" skips a line; "Ir a mi siguiente
  intervención" jumps straight to the cue before your next line, folding the
  skipped lines away.
- **Your own scripts.** Create and edit scripts with any number of characters.
- **Private by design.** No accounts, no analytics, no network access.
  Speech recognition is forced on-device
  (`requiresOnDeviceRecognition = true`). See the
  [privacy policy](https://virensdd.github.io/rocinante-ios/privacy.html).

## Requirements

- Xcode 27.2 or later, iOS 27 SDK.
- Runs on iOS / iPadOS 26.5 or later (iPhone, iPad, iPhone Duo).

## Build and test

```bash
xcodebuild test -project rocinante.xcodeproj -scheme rocinante \
  -destination 'platform=iOS Simulator,name=iPhone Duo' \
  -parallel-testing-enabled NO -only-testing:rocinanteTests
```

To run on your own iPhone, select your team under *Signing & Capabilities*.

## Structure

Clean-architecture layers, wired together in `ContentView` (composition root):

| Folder | Contents |
|---|---|
| `rocinante/Domain` | Entities (`Script`, `Role`, `ScriptLine`) and service / repository protocols |
| `rocinante/Application` | `RehearsalViewModel` (the rehearsal state machine), failures, SwiftUI views |
| `rocinante/Infrastructure` | Speech recognition, text-to-speech, word matching, SwiftData persistence |
| `rocinanteTests` | Unit tests with in-memory mocks |
| `rocinanteUITests` | Smoke and accessibility audit tests (see [docs/accessibility.md](docs/accessibility.md)) |
| `docs/specs` | Product and UI spec (`theatre-ui.md`), including the release plan |
| `docs/*.html` | Support and privacy pages (GitHub Pages) |
| `tools` | `make_app_icon.swift`, which draws the app icon |

## Licence

[MIT](LICENSE) © 2026 Viren Dhanwani. The bundled *Don Quijote* scene is
adapted from a public-domain text.

## Support

Questions or bugs: see the [support page](https://virensdd.github.io/rocinante-ios/)
or write to virendhanwani@gmail.com.
