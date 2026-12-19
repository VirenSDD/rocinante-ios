# Accessibility

What Rocinante supports, how it is tested, and what can be claimed on the
App Store (task T19 in `docs/specs/theatre-ui.md`).

## Automated checks

`rocinanteUITests/AccessibilityAuditTests` runs Xcode's accessibility audit
on every main screen (catalog, About, new script, edit script, and the
rehearsal while speaking, listening, after a mismatch, after a failure and
when finished), three times each: light, dark, and the largest text size (AX5).
Each run attaches a screenshot to the test report.

```
xcodebuild test -project rocinante.xcodeproj -scheme rocinante \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -parallel-testing-enabled NO -only-testing:rocinanteUITests
```

The tests launch the app with `-uiTesting` (debug builds only, see
`UITestSupport.swift`): scripts live in memory, and the voice and the
microphone are scripted, so no permissions or sound are needed.

### What the audit skips, and why

| Skipped | Reason | Check instead |
|---|---|---|
| Navigation bar text size, clipping and contrast | Drawn by iOS, which caps its text size | By eye; hold a bar button to see the large content viewer |
| "Partially unsupported" Dynamic Type | The audit enlarges text in place and loses track of text that moves | The AX5 screenshots |
| Clipping in single-line text fields | They scroll instead of wrapping | Type a long value |
| Text scrolled under the navigation bar (listed by name in two tests) | The audit judges it at its old position | The same text on other screens |
| Contrast flags on the rehearsal screen that the screenshot disproves | Next to the curtains the audit reads the velvet as the background | The test measures the text and background pixels and still fails below 4.5:1 |
| Contrast and Dynamic Type at AX5 | Same colours as the light run; text is already at its largest | — |

## Colours

Text and prominent buttons use these instead of the system colours, which
fall short of 4.5:1. Each has an Increase Contrast variant.

| Colour | Use |
|---|---|
| `AccentColor` | Links and tinted text on the app's backgrounds (curtain red, T1) |
| `AccentFill` | Fill behind white text: prominent buttons, the user's bubbles |
| `SecondaryText` | Supporting text, instead of `.secondary` |

Phase and character colours appear only in icons, dots and backgrounds,
always next to text.

## Manual checklist

Not done yet for 1.0. Run it on a real iPhone before claiming a label below.

- [ ] **VoiceOver:** create a script, rehearse it to the end, edit and delete
      it. A mismatch, a failure and the end of the rehearsal are announced.
- [ ] **VoiceOver while listening:** the recognizer doesn't take VoiceOver's
      own voice for the user's line (try with and without headphones).
- [ ] **Voice Control:** every button answers to its visible name.
- [ ] **Full Keyboard Access:** every button is reachable.
- [ ] **Increase Contrast, Reduce Transparency, Bold Text, Button Shapes,
      Smart Invert:** nothing disappears or overlaps.
- [ ] **Reduce Motion:** no scrolling animation or pulsing microphone.
- [ ] **iPad and iPhone Duo** at AX5, portrait and landscape.

## Known limitations

- Nothing announces "your turn" to VoiceOver: the microphone is already
  open and would hear it. The cue is the other character's voice stopping.
- Voice Control and the rehearsal both listen to the microphone, so spoken
  commands may end up in the transcription.
- The phase label ("Te escucho", "Hablando…") sits at the top of the
  conversation and scrolls away in long scenes.

## App Store accessibility labels

Claim a label only once its evidence is complete.

| Label | Answer for 1.0 | Evidence |
|---|---|---|
| VoiceOver | Not yet | Labels pass the audit; manual check pending |
| Voice Control | Not yet | Manual check pending; see limitations |
| Larger Text | Ready after a look on a device | AX5 audits and screenshots |
| Dark Interface | Yes | Dark audits |
| Differentiate Without Color | Yes | Phases and characters always have text |
| Sufficient Contrast | Yes | Light and dark audits; own colours ≥ 4.5:1 |
| Reduced Motion | Not yet | Handled in code; manual check pending |
| Captions | Yes | Every spoken line is shown as text |
| Audio Descriptions | Not applicable | No video |
