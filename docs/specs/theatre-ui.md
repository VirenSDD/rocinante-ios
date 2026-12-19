# Spec: Theatre UI redesign

Status: **Draft — not implemented**
Owner: Viren Dhanwani
Last updated: 2026-11-08

## 1. Why

Rocinante works and looks clean, but it reads as a generic iOS app: grey
material cards, the default blue accent, and a chat UI. The goal is to make it
**feel like a stage** — curtains, a spotlight on the line being spoken, and a
catalog that looks like a shelf of play programmes — without losing the
simplicity that makes it easy to use mid-rehearsal.

A second goal is functional: today the user's own line is shown in full while
they are supposed to recite it from memory. The memorisation tasks (section 5,
group C) fix that.

## 2. Principles

1. **The stage is the hero.** Chrome (toolbars, buttons) stays system-native
   (Liquid Glass); the content area gets the theatrical treatment.
2. **Readable first.** Script text must hit WCAG AA contrast on top of every
   background, in light and dark mode, at all Dynamic Type sizes.
3. **Motion is optional.** Every animation has a `accessibilityReduceMotion`
   fallback (crossfade or none). Every translucent/blur effect respects
   `accessibilityReduceTransparency`.
4. **Adaptive, never fixed.** No hard-coded widths/heights based on device.
   Everything must work on iPhone (folded and unfolded iPhone Duo), iPad in
   any window size, and both orientations.
5. **No new dependencies.** SwiftUI, SF Symbols, system fonts and assets only.
6. **UI strings stay in Spanish** (the app's current language) and go into a
   String Catalog when one exists.
7. **Accessibility and Apple's Human Interface Guidelines are requirements,
   not polish.** Every task must pass the Definition of Done in section 2.1.
   A task is not done if it only "looks right".

### 2.1 Definition of Done (applies to every task)

Each task's own acceptance criteria are *in addition to* this list. Reviewers
check it on every PR; copy it into the PR description and tick it.

**Accessibility (iOS)**
- [ ] **VoiceOver:** every interactive element has a meaningful Spanish label,
      hint where the action is not obvious, correct traits (`.isButton`,
      `.isHeader`, `.updatesFrequently`…) and a logical reading order.
      Decorative elements (curtains, spotlight, confetti, ornaments) are
      `accessibilityHidden(true)`. State changes that matter (phase, accepted /
      failed line) are announced (`AccessibilityNotification.Announcement`)
      without talking over the TTS voice.
- [ ] **Dynamic Type:** layouts work from xSmall to AX5 (accessibility XXXL).
      No clipped or truncated script text; layouts switch to vertical stacks
      at accessibility sizes (`dynamicTypeSize.isAccessibilitySize`).
- [ ] **Contrast:** text ≥ 4.5:1 (≥ 3:1 for text ≥ 18 pt / bold 14 pt),
      meaningful non-text UI ≥ 3:1, verified in light, dark and with
      **Increase Contrast** on (provide high-contrast colour variants in the
      asset catalog).
- [ ] **Differentiate Without Color:** no information conveyed by colour
      alone (phase, character, diff results, mismatch). Pair colour with an
      icon, shape, text or pattern.
- [ ] **Reduce Motion:** every animation has a non-moving alternative
      (crossfade or instant). No parallax, zoom or sway when it is on.
- [ ] **Reduce Transparency:** materials/blur fall back to solid colours.
- [ ] **Bold Text, Smart Invert, Button Shapes:** checked; images and the
      spotlight are excluded from Smart Invert (`accessibilityIgnoresInvertColors`).
- [ ] **Voice Control & Full Keyboard Access:** every action reachable; custom
      gestures (press-and-hold to peek, swipe) have a visible or
      `accessibilityAction` equivalent. Note: Voice Control competes with the
      app's own microphone use; the rehearsal must still be operable by
      Switch Control / keyboard.
- [ ] **Touch targets ≥ 44×44 pt.**
- [ ] **Sound & haptics are never the only signal:** applause, beeps and
      haptics always have a visual equivalent; respect the silent switch and
      app setting.
- [ ] **Hearing:** anything spoken by the app is also shown as text (already
      true for script lines; keep it true for new prompts).
- [ ] **Cognitive:** no time limits the user can't extend; auto-advance (T18)
      is off by default and announced; animations ≤ ~1.5 s and skippable.
- [ ] **Accessibility audit passes:** Xcode Accessibility Inspector audit has
      no issues on the changed screens, and the UI test calling
      `XCUIApplication().performAccessibilityAudit()` passes (see T19).

**Apple Human Interface Guidelines**
- [ ] **Platform conventions:** system navigation (NavigationStack, sheets,
      toolbars, context menus, swipe actions) keep their standard behaviour;
      the theatrical styling applies to *content*, not to system chrome. Do
      not restyle the navigation bar, tab bar, alerts, or system controls
      against HIG (Liquid Glass toolbars stay native).
- [ ] **Layout:** respects safe areas, iPhone Duo reserved regions (fold /
      cameras), size classes; no idiom or orientation checks for layout.
- [ ] **Typography:** text styles (`.body`, `.headline`…) instead of fixed
      point sizes, so Dynamic Type works; serif only for script content.
- [ ] **Colour:** semantic/system colours for UI chrome; custom colours
      defined in the asset catalog with dark + high-contrast variants.
- [ ] **SF Symbols:** used at matching weights/scales with text; custom
      symbols only if no system one fits.
- [ ] **Motion:** purposeful, brief, interruptible; matches HIG "Motion".
- [ ] **Feedback:** standard haptics (`sensoryFeedback`) used as HIG
      describes (success / error / selection), not decoratively.
- [ ] **Privacy UX:** permission requests only when the feature is used, with
      a clear purpose string; app remains usable (catalog, editor) if mic or
      speech permission is denied, with a path to Settings.
- [ ] **App Store Review Guidelines:** nothing in the change conflicts with
      them (notably 4.0 Design, 5.1 Privacy, 2.5.x software requirements:
      public APIs only).

**Engineering**
- [ ] SwiftUI previews: light, dark, AX5 Dynamic Type, Reduce Motion,
      narrow (320 pt) and wide (unfolded Duo / iPad) sizes.
- [ ] Unit tests for any logic; UI test for any new flow.
- [ ] No new warnings (Swift compiler, SwiftLint).

Reference documents (check the current versions when implementing):
- Apple HIG — Accessibility, Color, Typography, Motion, Layout, Materials, Playing audio:
  https://developer.apple.com/design/human-interface-guidelines/
- Accessibility for SwiftUI / UIKit:
  https://developer.apple.com/accessibility/
- App Store Review Guidelines:
  https://developer.apple.com/app-store/review/guidelines/
- WCAG 2.2 AA as the contrast/target-size baseline.

## 3. Visual language (shared reference)

| Token | Value / intent |
|---|---|
| `stageBackground` | Near-black warm (`#120C0A`-ish) in both appearances; the stage is always dark |
| `curtain` | Deep velvet red (`#7A1020` → `#3D0810` gradient for folds) |
| `curtainTrim` | Muted gold (`#C9A24A`) for tassels, borders, ornaments |
| `spotlight` | Warm white (`#FFF4D6`) radial light, ~25–35% opacity at centre |
| `accent` | Replaces system blue: curtain red for prominent buttons, gold for highlights |
| `scriptFont` | Serif: `.system(.body, design: .serif)` (New York), Dynamic Type aware |
| `uiFont` | System (SF Pro) for labels, buttons, metadata |
| `dimmedLine` | Past lines at 60% opacity, current line 100% (45% falls to 4.0:1 on the stage) |

The catalog screen may keep a lighter "theatre lobby" feel (cream paper
background in light mode) while the rehearsal screen is always the dark stage.
Decided in T1: the light lobby for the catalog.

## 4. Codebase notes for implementers

- Views live in `rocinante/Application/Views/`. The rehearsal screen is
  `SessionView.swift` (chat bubbles = `DialogueBubble`), the picker is
  `CatalogView.swift` (`CatalogRow`), the editor is `ScriptEditorView.swift`.
- State comes from `RehearsalViewModel` (`phase`, `currentLine`,
  `liveTranscription`, `availableScripts`). Domain entities (`Script`, `Role`,
  `ScriptLine`) are plain structs; persistence is SwiftData
  (`Infrastructure/SwiftData/PersistedScript.swift`).
- **Schema changes:** some tasks add stored fields. The SwiftData models are
  currently unversioned. Any task marked *Schema change* depends on **T0**.
  New fields must follow the iCloud-ready rules in T0 (optional or defaulted,
  no unique constraints, optional relationships).
- **Known model issue (fix in T0):** `PersistedRole.id` and
  `PersistedScriptLine.id` are `@Attribute(.unique)` globally, so two scripts
  that both have a role `"marido"` (or a line `"l1"`) collide. IDs only need to
  be unique within their script; uniqueness is enforced in code (see T0).
  Seen in practice: the bundled Quijote scene loses its lines to "Una cuestión
  de honor" (both use `l1`…) and its rehearsal ends instantly.
- **Line matching is word-based.** `WordMatchComparisonService` scores the
  spoken words against the line in order (word edit distance; punctuation,
  case and accents ignored), threshold 0.80. It replaced
  `NLEmbedding.sentenceEmbedding`, which is missing on iOS 27.2 (verified on
  device; the API is not deprecated, it just returns nil). `NLContextualEmbedding`
  works on device but, mean-pooled, scored an unrelated line 0.82, so it is not
  a drop-in. A meaning-based "lenient mode" could return under T18 after
  calibration with real recordings.
- Tests use mocks in `rocinanteTests/Mocks/`. View-model logic added by any
  task must come with unit tests; purely visual work needs SwiftUI previews
  for light/dark, large Dynamic Type, and a narrow + a wide size.

## 5. Tasks

Each task is designed to be picked up on its own branch. "Depends on" lists
hard dependencies only; "Soft" means it reads better after another task but
can ship with local placeholders.

### Group A — Theatre look (priority)

---

#### T1 · Theme foundation

- **Depends on:** —
- **Size:** S
- **Files:** new `Application/Theme/Theme.swift`, `Assets.xcassets` (colour sets), `AccentColor`.

Create a single place for the visual tokens in section 3: colour sets in the
asset catalog (with dark variants where relevant), a `Theme` namespace with
`Color` / `Font` accessors, and a `ViewModifier` for the script text style
(serif, line spacing, Dynamic Type). Change `AccentColor` from system blue to
the curtain red. Decide and document whether the catalog uses the dark stage
or the light "lobby" look.

**Acceptance**
- [x] All tokens from section 3 exist and are used by at least one preview.
- [x] Contrast of script text on `stageBackground` ≥ 4.5:1 (document the ratios).
- [x] No visual change elsewhere besides the accent colour.

**Done:** `Application/Theme/Theme.swift` (ratios in its header). The catalog
keeps the light "lobby" look in the system's light and dark modes; the dark
stage is for the rehearsal screen (T2). Script lines use the serif
`scriptText()` style. The accent fill is lighter in dark mode (`C8304A`): the
deep velvet red only reaches 1.9:1 against dark backgrounds.

---

#### T2 · Curtain backdrop

- **Depends on:** — (Soft: T1)
- **Size:** M
- **Files:** new `Application/Views/Stage/CurtainBackdrop.swift`, `SessionView.swift`.

A reusable background view: dark stage floor, velvet curtains framing the left
and right edges and a valance (pelmet) across the top, with gold trim.

- Draw it with SwiftUI shapes/gradients (`Canvas` or `Path`) so it scales to
  any size and needs no bitmap assets. Folds are vertical gradient bands with
  a subtle sine-wave hem at the bottom.
- Curtain width is proportional (e.g. 6–10% of width per side, clamped), so
  on narrow screens it is a thin frame and on unfolded Duo / iPad it is more
  generous. Content must never sit under the curtains: expose the "stage
  opening" insets via `safeAreaInset` / `contentMargins` or a preference key.
- Optional subtle idle motion (curtain sway, a few points, 6–8 s loop),
  disabled with Reduce Motion and in Low Power Mode.
- Used as the background of `SessionView`; the chat bubbles sit on the stage.

**Acceptance**
- [ ] Looks correct from 320 pt to 1366 pt wide, portrait and landscape.
  Checked: iPhone 18 Pro / Pro Max and iPad Pro 13" portrait. Not yet:
  320 pt (previews only) and landscape.
- [x] Text never overlaps the curtains at any Dynamic Type size.
- [x] Reduce Motion → static; Reduce Transparency → no blur.
- [x] GPU usage idle-stable (no continuous redraw when the sway is off).

**Done:** `Application/Views/Stage/CurtainBackdrop.swift`. `StageMetrics`
sizes the curtains (6 % of the width per side, 12–80 pt) and the valance
(5 %, 16–52 pt); `SessionView` pads its content by the same numbers, so
nothing sits under them. The rehearsal screen is always dark (forced dark
colour scheme and a stage-coloured navigation bar). No sway: the backdrop is
static, which also settles Reduce Motion, Low Power Mode and the GPU budget.
Other characters' lines and the small capsules use the opaque
`Theme.stageSurface` instead of the see-through system fill, whose contrast
the accessibility audit can't judge over the curtains. Side effect: on
iPhones the two action buttons no longer fit side by side and stack.
On the iPhone 18 Pro Max the audit still flagged small labels close to the
curtains ("SANCHO PANZA", "Similitud") that measure about 9.5–9.8:1, so on
the rehearsal screens a contrast issue is now checked against the
screenshot's pixels and only exempted at 4.5:1 or more.

---

#### T3 · Spotlight on the current line

- **Depends on:** — (Soft: T1, T2)
- **Size:** M
- **Files:** `SessionView.swift`, new `Application/Views/Stage/Spotlight.swift`.

A warm radial "follow spot" lights the current line; everything else is in
half-darkness.

- Track the current bubble's frame with an anchor preference
  (`anchorPreference` / `onGeometryChange`) and render an elliptical radial
  gradient centred on it, in an overlay with `.blendMode(.plusLighter)` or
  `.screen` over the stage, behind the text.
- Past lines dim to `dimmedLine` opacity; the current line is full opacity.
- When the line changes, the spot glides to the new bubble (spring,
  ~0.5 s) and briefly tightens, like a spot operator refocusing. Reduce
  Motion → crossfade between positions.
- Spot colour hints at the phase: warm white while a character speaks, a
  slightly cooler/brighter white while listening to the user, a short red
  flicker on `.mismatch`, gold on `.finished`. Keep it subtle.
- A faint cone from the top edge to the spot (optional, nice-to-have).

**Accessibility notes**
- The spot is never the only cue for "current line": the current bubble also
  gets a visible marker (e.g. a small "▶ Ahora" label or a border) for
  Differentiate Without Color / low vision users.
- VoiceOver focus moves to the current line when it changes (unless the user
  is interacting elsewhere).

**Acceptance**
- [ ] Spot follows the current line while scrolling, and survives rotation and Duo fold/unfold.
- [ ] Phase colour changes visible but text contrast stays ≥ 4.5:1.
- [ ] VoiceOver unaffected (the spotlight is `accessibilityHidden`).

---

#### T4 · Generated play covers

- **Depends on:** — (Soft: T1)
- **Size:** M
- **Files:** new `Application/Views/Covers/PlayCoverView.swift`, new `Application/Views/Covers/CoverStyle.swift`.

Every script gets a cover that looks like a theatre programme or play
poster, generated from its data, no images needed.

- `CoverStyle` is derived deterministically from the script id (stable hash,
  not `hashValue`): a palette (from a curated list of ~8 poster palettes), a
  layout (e.g. *Art Deco frame*, *Playbill*, *Modern minimal*, *Classic
  ornament*) and an emblem (SF Symbol: `theatermasks`, `crown`,
  `heart.fill`, `moon.stars`, `flame`, etc.).
- Content: title in large serif, roles in small caps ("con MARIDO · MUJER ·
  AMANTE"), language, and a small ornament/rule. Programme proportions (≈ 2:3).
- Title fits with `ViewThatFits` / `minimumScaleFactor`; long titles wrap.
- Must render well at thumbnail (~110 pt wide) and large (~400 pt) sizes.

**Accessibility notes**
- The cover is one VoiceOver element: "Portada de «título», N personajes".
- Title text on the cover meets contrast for every palette (unit-test the
  palette list against 4.5:1); at AX sizes the grid shows the title as real
  text below the cover rather than shrinking it inside the artwork.

**Acceptance**
- [ ] Same script → same cover across launches; different scripts look distinct.
- [ ] Previews for all layouts × light/dark × very long title × 1 role / 7 roles.
- [ ] Unit test for the stable hash → style mapping.

---

#### T5 · Custom cover image

- **Depends on:** T0, T4
- **Size:** M · **Schema change**
- **Files:** `Script.swift`, `PersistedScript.swift`, repository adapters, `ScriptEditorView(Model).swift`, `PlayCoverView.swift`.

Let the user pick a photo (`PhotosPicker`) or take one (e.g. the real
programme) as the cover. Store a downscaled JPEG/HEIC
(`@Attribute(.externalStorage)`), max ~1200 px. The generated cover (T4) stays
the fallback and can overlay the title on the photo with a gradient scrim.
Bundled JSON scripts may reference an optional bundled cover asset name.

**Acceptance**
- [ ] Pick / replace / remove cover in the editor.
- [ ] Migration keeps existing scripts intact (no cover = generated).
- [ ] Image is downscaled before storage; memory stays reasonable with 50 scripts.

---

#### T6 · Catalog as a programme shelf

- **Depends on:** T4
- **Size:** M
- **Files:** `CatalogView.swift`.

Replace the vertical list of grey cards with an adaptive grid of covers
(`LazyVGrid` with `.adaptive(minimum: 150)`), like programmes on a shelf.

- Tapping a cover opens a detail sheet (or zoom navigation transition,
  `.navigationTransition(.zoom)`) with the large cover, metadata and a
  "¿Qué papel interpretas?" role picker. Role chips move here from the row.
- Keep edit / delete via context menu; the "+" toolbar button stays. An empty
  library shows an inviting empty state ("El escenario está vacío…" + create).
- Optional header: "Seguir ensayando" with the last script/role used (needs
  only a `@AppStorage` value, no schema change).

**Acceptance**
- [ ] 1 column on the smallest iPhone, 2–3 on regular iPhones, more on Duo unfolded / iPad.
- [ ] Zoom transition falls back gracefully with Reduce Motion.
- [ ] All existing actions (start, edit, delete, create) still reachable, incl. VoiceOver.

---

#### T7 · Character colours and avatars

- **Depends on:** — for part (a); T0 for part (b)
- **Size:** S (a) + M (b) · (b) is a **Schema change**
- **Files:** `SessionView.swift`, new `Application/Views/Stage/RoleAvatar.swift`; (b) `Role.swift`, persistence, editor.

(a) Replace the hash-to-system-colour palette with a curated, stage-friendly
palette (legible on the dark stage) and show a circular avatar (initials or
emoji) next to each character's lines, with the role name under it.
(b) Let the user choose each role's colour and emoji/initials in the editor;
persist on the role.

**Acceptance**
- [ ] All palette colours ≥ 3:1 against `stageBackground` for non-text UI, text inside bubbles ≥ 4.5:1.
- [ ] Avatars respect Dynamic Type and are combined into the bubble's VoiceOver label.

---

#### T8 · Curtain open / close and curtain call

- **Depends on:** T2
- **Size:** M
- **Files:** `SessionView.swift`, `CurtainBackdrop.swift`, `RehearsalView.swift`.

- **Opening:** when a rehearsal starts, closed curtains part (≈1.2 s) to reveal
  the stage, then the first line is spoken. Tappable to skip.
- **Closing:** on `.finished`, curtains close, then the "Ensayo completado"
  card appears in front of them with a short applause sound (bundled, CC0 or
  self-recorded, respecting the silent switch) and a light confetti of
  flowers/roses (`Canvas` particles, ≤ 2 s).
- Reduce Motion → crossfade; sound can be disabled in settings (T18) and
  never plays while the mic is active.

**Acceptance**
- [ ] Animation never delays the first spoken line by more than 1.5 s.
- [ ] No audio-session conflicts with TTS or speech recognition.

---

#### T27 · Hinge-driven curtain (iPhone Duo)

- **Depends on:** T2, T8 (curtain view with an `openness` value)
- **Size:** S
- **Files:** `CurtainBackdrop.swift`, `SessionView.swift`, new
  `Application/Views/Stage/HingeCurtain.swift`, `RehearsalViewModel.swift`
  (pause / resume only).

On an iPhone Duo the curtains follow the hinge: unfolding the phone opens
them, folding it towards a tent or laptop shape draws them closed. The phone
itself becomes the curtain rope.

- **API:** SwiftUI `.onHingeChange { old, new in … }` (iOS 27.1+, so
  `if #available(iOS 27.1, *)`; the app supports 26.5). `new.hinge` is a
  `DeviceHinge` with `angle` (`Angle`, 0° shut … 180° flat) and `status`
  (`.closed`, `.partiallyOpen`, `.fullyOpen`), or `nil` on devices without a
  hinge or when the view leaves a hierarchy that reports one. With `nil`,
  everything behaves exactly as T8.
- **Mapping (pure, unit-tested):** `HingeCurtain.openness(for angle:)` maps
  ~100° → 0 (closed) and ~170° → 1 (open), eased, clamped. Apple warns that
  the rate and precision of angle updates are system policy, so animate
  towards each new value with a short spring instead of jumping, and never
  assume a fixed update frequency.
- **Which screen:** when the hinge is shut the outer screen is lit and the
  app runs there with the normal T8 curtains. Hinge tracking applies only
  while the app is on the inner screen.
- **Intermission ("Entreacto"):** closing past the threshold during a
  rehearsal pauses it: speech and mic stop, the curtains meet, and a small
  "Entreacto · abre el teléfono para continuar" card sits in front. Opening
  again replays the current line (same path as `retryAfterFailure()` /
  `processNextLine()`). Use hysteresis (pause below ~100°, resume above
  ~120°) so a hand resting near the threshold doesn't flicker.
- **Precedence:** T8's scripted opening and closing win while they play;
  the hinge takes over afterwards. On `.finished` the curtains stay closed
  whatever the angle.
- **Never required:** the hinge is a shortcut, never the only way to do
  something. Every action stays available by touch.
- **Accessibility:** Reduce Motion → no live tracking; curtains cross-fade
  between open and closed at the thresholds. VoiceOver announces
  "Entreacto, ensayo en pausa" and "Se abre el telón".

**Acceptance**
- [ ] Simulator: `set_posture half_open` at 90°, 110°, 130°, 150°, 179° gives
      closed → mostly closed → half → mostly open → open curtains.
- [ ] Folding below the threshold during a line pauses within 0.5 s;
      unfolding replays that line. No flicker when held at ~110°.
- [ ] Non-Duo devices and iOS 26.x: identical to T8 (no hinge code runs).
- [ ] Unit tests for the angle → openness mapping and the hysteresis.

---

#### T9 · Responsive bubble width (iPhone Duo / iPad)

- **Depends on:** —
- **Size:** XS
- **Files:** `SessionView.swift` (`DialogueBubble`, currently `.frame(maxWidth: 280)`).

Replace the fixed 280 pt cap with a width relative to the container (e.g.
~75% of the stage opening, clamped to a comfortable reading measure of
~60–70 characters). Use `containerRelativeFrame` or the stage insets from T2.

**Acceptance**
- [x] Comfortable line length on 320 pt iPhone, unfolded Duo, and 13" iPad.

**Done:** `BubbleWidth.maxTextWidth` — 75 % of the column (at least 280 pt,
always leaving a 44 pt gap on the other side), with the text capped at a
500 pt reading measure scaled with Dynamic Type. Covered by `BubbleWidthTests`.

---

### Group B — Live feedback

---

#### T10 · Word-by-word highlighting and mismatch diff

- **Depends on:** —
- **Size:** M
- **Files:** new `Domain/Services/LineDiff.swift` (pure function), `RehearsalViewModel.swift`, `SessionView.swift`.

While the user speaks, words of the expected line light up (gold) as they
are recognised. On `.mismatch`, replace "Similitud: 62 %" with a word-level
diff: missing words underlined in red, substituted words struck through
with the heard word above, extra words in grey.

- Implement as a pure, tested function: normalise (case, diacritics,
  punctuation, like `AppleSemanticComparisonService` does) and align with
  a word-level LCS / Levenshtein.
- The pass/fail decision still uses semantic similarity; the diff is
  only visual feedback.

**Acceptance**
- [ ] Unit tests for accents ("papa"/"papá"), punctuation, reordered and missing words.
- [ ] Highlight updates at transcription rate without dropping frames.

---

#### T11 · Live voice waveform

- **Depends on:** —
- **Size:** M
- **Files:** `AudioTranscriptionService.swift` (protocol), `AppleAudioTranscriptionService.swift`, mock, `SessionView.swift`.

Expose a normalised input level stream (RMS from the existing
`AVAudioEngine` tap, throttled to ~20 Hz) on the transcription service
protocol. Show it as a small animated waveform / "breathing" glow at the
user's position while `.listening`, replacing the pulsing mic icon.

**Acceptance**
- [ ] No extra audio taps; level computed on the existing buffer.
- [ ] Mock updated; view-model test covers level forwarding.

---

#### T12 · Progress in the header

- **Depends on:** —
- **Size:** S
- **Files:** `RehearsalViewModel.swift` (computed `progress`), `SessionView.swift`.

A thin progress ring or bar in the navigation title area: "Línea 12 de 66",
animated as lines advance, with the user's lines marked as ticks.

**Acceptance**
- [ ] Unit test for progress computation (including skipped lines).

---

### Group C — Memorisation

---

#### T13 · Memory levels (hide the user's line)

- **Depends on:** —
- **Size:** M
- **Files:** new `Domain/Entities/MemoryLevel.swift`, new `Domain/Services/LineMasker.swift`, `RehearsalViewModel.swift`, `SessionView.swift`, `CatalogView.swift` (picker).

Before starting, the user picks how much of their own line is visible:

| Level | Example ("¡No estoy en Barcelona, estoy aquí!") |
|---|---|
| Texto completo | ¡No estoy en Barcelona, estoy aquí! |
| Iniciales | ¡N e e B, e a! |
| Primeras palabras | ¡No estoy… |
| Oculto | ••••• (tap-and-hold to peek) |

- Peeking (press and hold the bubble) reveals the line and records a
  "hint used" for the session. It must also be available as a visible
  "Ver pista" button and as a VoiceOver custom action, since press-and-hold
  is not discoverable or usable for everyone.
- Once the line is accepted, it is revealed in full (with T10 highlighting).
- Masking is a pure, tested function that keeps punctuation.

**Acceptance**
- [ ] Unit tests for each level incl. punctuation, ¿¡, numbers, single-word lines.
- [ ] VoiceOver does not read hidden text; "Mantén pulsado para ver la línea" hint.

---

#### T14 · Progressive mode

- **Depends on:** T13, T15
- **Size:** S

Each completed run of a script/role automatically raises the memory level
for lines the user got right without hints; lines that failed stay at the
easier level.

---

#### T15 · Rehearsal history and stats

- **Depends on:** T0
- **Size:** M · **Schema change**
- **Files:** new `PersistedRehearsalSession` model, repository, `RehearsalViewModel.swift`, `CatalogView.swift`.

Persist each run: script, role, date, lines attempted / passed first try /
skipped / hints used, per-line results. Surface on the cover detail
(T6): last rehearsed, best score, % memorised, and "Líneas que más fallas"
(button to rehearse only those, via T16). A simple streak ("3 días seguidos")
on the catalog header.

**Acceptance**
- [ ] Deleting a script deletes its history.
- [ ] Stats computed in a testable domain service, not in views.

---

### Group E — Navigation and scenes

Today a rehearsal always starts at line 1, plays every line in order, and the
skip button is hidden while the app speaks. A character with 5 lines in a
300-line play has to sit through ~295 synthetic lines. These tasks fix that.
They are independent of each other: each one adds value on its own, and where
one improves another it is listed as *Soft*.

---

#### T22 · Skip while the app is speaking — *v1.0*

- **Depends on:** —
- **Size:** XS
- **Files:** `SessionView.swift` (`actionBar`).

`RehearsalViewModel.skipCurrentLine()` already works in any phase, but
`actionBar` shows `EmptyView()` during `.appSpeaking`. Show the "Saltar"
button (and a "Pausa" if cheap) while the app speaks too.

**Acceptance**
- [ ] "Saltar" visible and working during `.appSpeaking`; TTS stops immediately and the next line starts.
- [ ] VoiceOver: button reachable while TTS speaks; no overlapping speech.

---

#### T16 · Start from any line / rehearse a range

- **Depends on:** —
- **Size:** M
- **Files:** `RehearsalViewModel.swift` (`startRehearsal(scriptId:as:from:to:)` or a `RehearsalRange` value), cover detail / catalog UI.

Start at any line, or rehearse a range, or only a selected set of lines
(used by "líneas que más fallas" in T15). Lines before the start are shown as
already passed context. Without T24 the range is picked by line number /
text; with T24 it can also be picked by scene.

**Acceptance**
- [ ] Unit tests: start mid-script, end before the last line, single-line range, set of non-contiguous lines.

---

#### T23 · Jump to my next line

- **Depends on:** — (Soft: T18 cue-only mode)
- **Size:** S
- **Files:** `RehearsalViewModel.swift` (`jumpToNextUserLine()`), `SessionView.swift`.

A "Ir a mi siguiente intervención" button (visible whenever the current line
is not the user's) that jumps to the line **before** the user's next line, so
they hear their cue, then speak. Skipped lines are shown collapsed
("12 líneas omitidas", tap to expand) so context isn't lost.

**Acceptance**
- [ ] Unit tests: next user line is immediate / far away / none left (→ finished); user line at index 0 (no cue).
- [ ] Skipped lines are not counted as failures in stats (T15).

---

#### T24 · Scenes and acts

- **Depends on:** T0 · **Schema change**
- **Size:** M–L
- **Files:** `Domain/Entities` (new `Scene` or a section marker on `ScriptLine`), persistence, `ScriptEditorView(Model).swift`, `SessionView.swift`, script format docs (T21), bundled JSON.

Structure a script into acts and scenes ("Acto I · Escena 2").

- **Model:** an ordered list of sections, each with a title and an optional
  act number, and lines belong to a section (or section markers inserted between
  lines; pick the simpler migration). Scripts without sections behave as one
  implicit section.
- **Editor:** insert / rename / delete scene headers; move lines between scenes.
- **Rehearsal:** scene headers appear as dividers in the conversation; the
  navigation bar shows the current scene; a scene picker lists
  **"Escenas en las que apareces"** first (scenes where the user's character
  has lines).
- **Format:** sections included in the shareable file format (T21) and the
  bundled samples.

**Acceptance**
- [ ] Existing scripts migrate as a single section, no data loss.
- [ ] Start rehearsal from a chosen scene; "only my scenes" filter works.
- [ ] VoiceOver: scene headers are headings (`.isHeader`) for rotor navigation.

---

#### T25 · Script overview and jump list

- **Depends on:** — (Soft: T24 for scene headers, T12 for the progress bar)
- **Size:** M
- **Files:** new `Application/Views/ScriptOverviewView.swift`, `SessionView.swift`.

A sheet (toolbar button "Índice") showing the whole play's structure: scene
headers (if T24), every line as a compact row with the speaker, and the user's
lines highlighted. Tap any row to continue the rehearsal from there.

- Respects the memory level (T13): the user's own lines are masked in the
  overview unless the level is "Texto completo"; other characters' lines are
  shown truncated to one line.
- If T12 exists, the progress bar becomes tappable with tick marks for the
  user's lines and scene boundaries, opening the overview at that point.

**Acceptance**
- [ ] Jumping from the overview resumes correctly in every phase (speaking, listening, mismatch).
- [ ] Usable with VoiceOver and at AX Dynamic Type sizes (rows wrap, no truncation of speaker names).

---

#### T26 · Resume where I left off

- **Depends on:** — (`@AppStorage` / small local store; no schema change needed)
- **Size:** S
- **Files:** `RehearsalViewModel.swift`, `CatalogView.swift`.

Remember the last line reached per script + role. When starting again, offer
"Continuar desde la línea 87" or "Empezar desde el principio". Cleared when
the rehearsal finishes.

**Acceptance**
- [ ] Survives app termination; deleted scripts clear their resume point.
- [ ] Unit tests for save / restore / clear.

---

### Group D — Rehearsal controls

---

#### T17 · Voices and speed per character

- **Depends on:** T0 (to persist)
- **Size:** M · **Schema change**
- **Files:** `TextToSpeechService.swift`, `AppleTextToSpeechService.swift`, `Role.swift`, editor.

Assign a system voice (filtered by the script's language) and a speech rate
to each role so characters sound different. Preview button in the editor.
Sensible defaults: alternate available voices automatically when none is set.

---

#### T18 · Rehearsal settings: auto-advance and cue-only

- **Depends on:** —
- **Size:** S–M
- **Files:** new `Application/Views/SettingsView.swift`, `RehearsalViewModel.swift`.

A settings sheet (gear in the catalog toolbar), stored with `@AppStorage`:
- **Auto-advance:** accept automatically when the live transcription
  crosses the threshold and the user pauses ~1 s, without pressing
  "He terminado". Off by default; never removes the manual button.
- **Cue-only:** the app only speaks the line immediately before each of the
  user's lines; other lines are shown but not spoken.
- Sound effects on/off (T8), haptics on/off, default memory level (T13).

---

### Group 0 — Groundwork

---

#### T0 · Versioned, iCloud-ready SwiftData schema

- **Depends on:** —
- **Size:** M
- **Files:** `Infrastructure/SwiftData/*`, `SwiftDataScriptRepository.swift`,
  `BundleScriptRepository.swift`, `Domain/Repositories/ScriptRepository.swift`,
  `ContentView.swift` (container setup), `RehearsalViewModel.swift` (catalog refresh),
  repository tests.

Groundwork for every task that adds stored fields (T5, T7b, T15, T17, T21)
**and** for a future iCloud sync (not planned yet). Sync is *not* enabled here;
the goal is that turning it on later is a configuration change, not another
risky migration.

**Why this matters now:** once a CloudKit schema is deployed to production it
is additive-only (fields can be added, never renamed or removed). Getting the
model right before any sync ships avoids being stuck with it forever.

**1. Versioned schema**
- Introduce `VersionedSchema` (`SchemaV1` = current models, `SchemaV2` = the
  iCloud-ready models below) and a `SchemaMigrationPlan`. Later tasks add
  `SchemaV3…`.

**2. Make the models compatible with SwiftData + CloudKit**

CloudKit sync rules that the current models break:

| Rule | Today | Change |
|---|---|---|
| No `@Attribute(.unique)` | `id` is unique on script, role and line | Remove the constraint; enforce uniqueness in code (see 3) |
| Every attribute optional or with a default | `id`, `title`, `text`, `order`… have no default | Give every stored property a default value |
| Relationships must be optional | `roles`, `lines` are non-optional arrays | Make them optional (`[PersistedRole]?`), wrap access in the repository |
| No `.deny` delete rules | uses `.cascade` | Keep `.cascade` (allowed) |

Domain types (`Script`, `Role`, `ScriptLine`) stay non-optional. Optionals and
defaults stay inside `Infrastructure/SwiftData`; the repository maps them.

**3. Uniqueness without a database constraint**

A device can't ask iCloud "is this ID taken?" before saving (it may be offline),
so CloudKit doesn't allow unique constraints. Uniqueness is guaranteed in code:
- **New records:** IDs are always random UUIDs (the editor already does this for
  scripts, roles and lines). Collisions are practically impossible.
- **Readable IDs in bundled JSON** (`marido`, `l1`): role and line IDs only need
  to be unique *within a script*. Lookups always go through the parent script,
  never global ID fetches. Bundled scripts keep stable script IDs so they can be
  recognised.
- **Upsert in the repository:** `save` keeps checking "does a script with this
  id exist?" before inserting (it already does), so one device never creates
  duplicates.
- **De-duplication pass:** a small `ScriptDeduplicator` that finds scripts with
  the same `id`, keeps one deterministically (e.g. latest `updatedAt`, ties broken
  by id), and deletes the rest. It runs after seeding, after an import, and
  (when sync exists) after remote changes arrive. This follows Apple's own
  documented pattern for Core Data/CloudKit de-duplication.

**4. Sync-friendly save and metadata**
- `save` updates characters and lines **in place by id** (insert new, update
  changed, delete removed) instead of deleting and recreating all children on
  every edit.
- Add `createdAt` and `updatedAt` to scripts (needed for de-duplication and
  "last edited" in the UI).
- Mark bundled sample scripts with `isSample` (or a `source` field) so seeding
  never duplicates them, and so a future sync can decide whether samples sync.
- Seeding: `seedIfEmpty` becomes "seed missing samples by id, then
  de-duplicate", so a second device (or a future iCloud restore) can't end up
  with two copies.

**5. Observable changes**
- Add a change notification to the `ScriptRepository` protocol (e.g.
  `func changes() -> AsyncStream<Void>`), so the catalog refreshes when data
  changes outside the current screen (imports today, iCloud tomorrow).
  `RehearsalViewModel` listens and calls `loadCatalog()`. Mocks updated.

**6. Composition root**
- Build the container with an explicit `ModelConfiguration` (sync disabled:
  `cloudKitDatabase: .none`), so enabling it later is a one-line change.
- Replace the `fatalError` on store-open failure with a recoverable error
  screen (offer to reset the local store only after confirmation).

**Acceptance**
- [ ] Upgrading from the current build preserves all user-created scripts, roles and lines (migration test with a V1 store fixture).
- [ ] Two scripts can both contain role `marido` and line `l1`.
- [ ] Models pass the CloudKit rules above. Checked by a debug-only test that builds
      a container with `cloudKitDatabase: .private(...)` against a test container
      identifier, or by reviewing against Apple's checklist if that isn't possible on CI.
- [ ] Editing one line of a 66-line script changes one line record, not 66+3.
- [ ] Launching twice / seeding twice never duplicates samples; the deduplicator has unit tests.
- [ ] Catalog refreshes after an import without leaving the screen.
- [ ] Repository and view-model tests updated; mocks implement `changes()`.

---

#### T19 · Accessibility baseline and automated audit

- **Depends on:** —
- **Size:** S–M
- **Files:** `rocinanteUITests/`, all views (fixes only), `docs/accessibility.md` (new).

Do this **first or in parallel with T1**, so every later task starts from a
clean, measurable baseline.

- Audit the current screens (catalog, editor, rehearsal) with Accessibility
  Inspector, VoiceOver, Dynamic Type AX5, Voice Control, Full Keyboard Access,
  Increase Contrast, Reduce Motion / Transparency. Fix what is found.
- Add UI tests that navigate every screen and call
  `try app.performAccessibilityAudit()` (launch the app with a test argument
  that uses mock speech/TTS services so it runs on CI without a mic).
- Add a UI test that launches at the largest accessibility text size
  (`-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`).
- Write `docs/accessibility.md`: what is supported, how to test manually,
  known limitations (e.g. Voice Control vs. app microphone).
- Prepare the answers for App Store Connect **Accessibility Nutrition Labels**
  (VoiceOver, Voice Control, Larger Text, Dark Interface, Differentiate
  Without Color, Sufficient Contrast, Reduced Motion, Captions, Audio
  Descriptions), and only claim what the tests and manual checks back up.

**Acceptance**
- [x] Accessibility audit UI tests pass on the current screens.
- [x] `docs/accessibility.md` exists, with a manual test checklist.
- [x] Nutrition label answers documented and justified.

**Remaining:** the manual checklist in `docs/accessibility.md` (VoiceOver,
Voice Control… on a real iPhone), needed before claiming those labels.

---

#### T20 · About screen: contact, credits and optional tip jar

- **Depends on:** — (the tip jar part depends on the business decisions below)
- **Size:** S (About) + M (tip jar)
- **Files:** new `Application/Views/AboutView.swift`, new `Infrastructure/StoreKitTipService.swift` (+ domain protocol + mock), `CatalogView.swift` (toolbar entry), `Products.storekit` (StoreKit config for testing).

The app has no About/contact section today. Add an "Acerca de Rocinante"
screen, reachable from the catalog toolbar (an `info.circle` button, or inside
the settings sheet from T18 if that lands first).

**Content**
- App icon, name, version and build (`CFBundleShortVersionString` / `CFBundleVersion`).
- Short description: what Rocinante is, "todo el procesamiento de voz se hace en tu dispositivo".
- **Contacto:** "Enviar comentarios" opens a mail composer (`MFMailComposeViewController`,
  falling back to a `mailto:` link) to a dedicated support address, pre-filled
  with app version, iOS version and device model (no personal data). Plus a link to
  GitHub Issues.
- **Código abierto:** link to the repository, licence name, and third-party
  credits/licences (scripts included, sounds from T8, etc.).
- **Privacidad:** link to the privacy policy (the same URL as in App Store Connect).
- **Valorar la app:** `requestReview` is *not* called from here automatically;
  provide a "Valorar en el App Store" link (`write-review` action URL).
- **Apoya el proyecto (optional tip jar):** see below.

**Tip jar rules (App Store compliance)**
- Tips are **consumable in-app purchases** via StoreKit 2 (e.g. three tiers:
  "Un café", "Un bocadillo", "Una cena"). They unlock nothing; the app is fully
  functional without them, and the copy must say so.
- **No external donation links (GitHub Sponsors, Ko-fi, PayPal…) inside the app**
  outside the US storefront unless we hold the relevant external-link entitlement
  (Guideline 3.1.1; EU: StoreKit External Purchase Link rules). External donation
  links live on the GitHub README / website instead.
- Show a thank-you state after purchase, handle pending / cancelled / failed
  transactions, and call `Transaction.finish()`. Use a `.storekit` config file so
  the flow is testable in the simulator and in unit tests.
- Never nag: no pop-ups asking for tips, no tip prompts during rehearsal.

**Accessibility notes**
- Standard `List`/`Form` layout so Dynamic Type and VoiceOver work out of the box.
- Prices read correctly by VoiceOver (use `Product.displayPrice`).

**Acceptance**
- [ ] About screen reachable in ≤ 2 taps from the catalog, all links work.
- [ ] Feedback mail works with and without a configured Mail account.
- [ ] Tip purchases work with the StoreKit test config (success, cancel, pending, failure).
- [ ] App Store Connect: in-app purchases created and attached to the first submission.
- [ ] Business prerequisites done before the tip jar ships: Paid Apps agreement,
      banking/tax info in App Store Connect, EU DSA trader status decided.

---

#### T21 · Share and import scripts (file-based) — *future release*

- **Status:** Backlog — not planned for v1. Noted so it isn't lost.
- **Depends on:** T0 (scoped IDs, so importing a script never collides with existing roles/lines)
- **Size:** M
- **Files:** `Domain/Entities/Script.swift`, new `Domain/Services/ScriptCodec.swift`, new `Infrastructure/ScriptDocument.swift` (Transferable), `CatalogView.swift`, `ContentView.swift`/`rocinanteApp.swift` (open-file handling), project Info settings (document type + exported UTI), new `docs/script-format.md`.

**Current state (2026-11-08):** no sharing or import exists. `Script` is
`Codable` and the bundled scripts are JSON decoded by `BundleScriptRepository`,
but users cannot export a script they created or import one from someone else.

**Goal:** someone creates a script and the rest of the cast import it in a
couple of taps (AirDrop, Messages, WhatsApp, Mail, Files).

- **File format:** a versioned JSON document with its own extension and UTI,
  e.g. `.rocinante` / `com.<owner>.rocinante.script`, conforming to
  `public.json`. Top-level `formatVersion`, `title`, `language`, `roles`,
  `lines`, optional `author`/`notes`. **Exclude** personal state such as
  `userRoleId` (each actor picks their own role on import), stats and history.
  Document the schema in `docs/script-format.md` so the future Android app and
  third-party tools can read and write it.
- **Export:** "Compartir guion" in the script's context menu / detail screen
  using `ShareLink` with a `Transferable` (`FileRepresentation` + plain JSON).
- **Import:**
  - Opening a `.rocinante` file from Files, AirDrop, Mail or a messaging app
    launches Rocinante (register the document type; handle `onOpenURL`).
  - "Importar guion" button using `fileImporter` (also accepts `.json`).
  - Preview before saving: title, characters, number of lines, then
    "Importar" / "Cancelar".
  - If a script with the same origin already exists: "Reemplazar" (update the
    cast's copy after edits) or "Guardar como copia".
- **Safety:** treat files as untrusted input. Validate the schema and
  `formatVersion`, cap the file size and line count, reject malformed data
  with a clear Spanish error, never crash.
- **Accessibility / HIG:** standard share sheet and document picker; import
  preview is a normal `Form`; meets section 2.1.
- **Later (ties into the "Compañía" idea):** cloud link sharing with live
  updates to the whole cast. Out of scope here; this task is local files only.

**Acceptance**
- [ ] Export → AirDrop / Messages → tap file on another device → script imported with role picker.
- [ ] Round-trip test: encode → decode yields an equal script (minus personal fields).
- [ ] Malformed / oversized / future-version files rejected gracefully (unit tests).
- [ ] Bundled sample scripts converted to (or readable as) the documented format.

---

## 6. Dependency overview

```
T19 (do first: accessibility baseline, used by every task's DoD)

T0 ──┬── T5 (needs T4)
     ├── T7b
     ├── T15 ── T14 (needs T13)
     ├── T17
     ├── T21 (future release: script sharing)
     └── T24 (scenes and acts)

T1 (soft for most of Group A)
T2 ── T8 ── T27 (iPhone Duo hinge)
T4 ──┬── T5
     └── T6

Independent: T1, T2, T3, T4, T7a, T9, T10, T11, T12, T13, T16, T18, T20,
             T22, T23, T25, T26
```

Suggested order for the theatre look: **T19 + T1 → T2 + T3 + T4 (parallel) → T6 → T8**,
with T9 slotted in anywhere (it is tiny and needed for iPhone Duo anyway).

## 7. Release plan

### 7.1 Version 1.0 (first App Store release)

Goal: ship a solid, honest, accessible version quickly and get feedback from
real casts. The full theatre look lands in 1.1.

**Release chores (not UI tasks; each independent)**

| ID | Chore | Why it blocks 1.0 |
|---|---|---|
| R1 | ✅ (Xcode 27.2, iOS 27.2 simulators) Accept the Xcode licence, build and test with Xcode 27.2 / iOS 27 SDK | Nothing builds today; the 27 SDK gives iPhone Duo full-screen support |
| R2 | ✅ (`com.virensdd.rocinante`) Final bundle ID (reverse domain, e.g. `com.<owner>.rocinante`) | Cannot be changed after the first upload |
| R3 | ✅ (windmill with speech-bubble sails, drawn by `tools/make_app_icon.swift`) App icon: 1024 px light, dark and tinted variants | The icon set has no images; upload validation fails |
| R4 | ✅ (only public-domain samples remain) Remove `cuestion_de_honor.json` (modern, likely copyrighted) or obtain written permission; keep public-domain samples only | Legal risk on the App Store and in a public repo |
| R5 | ✅ (`iphoneos`, device family 1,2) Supported platforms: iPhone + iPad only (drop macOS / visionOS unless tested) | Each platform needs its own testing, screenshots and review |
| R6 | ✅ `developmentRegion` = `es` (today `en` while the UI is Spanish); Spanish as primary App Store language | System-provided strings and the store listing should match the UI |
| R7 | ✅ `PrivacyInfo.xcprivacy` (no tracking, no collected data, required-reason APIs if any) | Required for App Store uploads |
| R8 | ✅ `ITSAppUsesNonExemptEncryption = NO` in Info settings | Avoids the export-compliance question on every upload |
| R9 | ✅ (GitHub Pages: `docs/index.html`, `docs/privacy.html`; App Store Connect answers in `docs/app-store-listing.md`) Privacy policy + support page (e.g. GitHub Pages), App Privacy = "Data Not Collected", DSA trader status = non-trader (no monetisation in 1.0) | Required App Store Connect metadata; non-trader keeps personal address private |
| R10 | ✅ (`docs/app-store-listing.md`, `docs/app-store/`) Store listing: screenshots (6.9" iPhone, 13" iPad, iPhone Duo if requested), description, keywords, age rating | Required metadata |
| R11 | ✅ Graceful failure paths: mic / speech permission denied (with link to Settings), language without on-device recognition, store-open failure (no `fatalError`). Done: `RehearsalFailure` + `FailureCard`, retry from the same line; the store error screen already existed | Review guideline 2.1 (crashes/bugs) and 5.1.1 (permissions) |
| R12 | ✅ (`RehearsalSmokeTests`) Tests green, plus a UI smoke test (launch → catalog → start rehearsal with mocks) | Confidence before TestFlight |
| R13 | TestFlight beta with a real theatre group (1–2 weeks) | Real-world speech recognition and small-role usability |
| R14 | Open-source prep (if the repo goes public at launch): `LICENSE`, `README`, personal author email in commits, check employment contract for side-project / IP clauses | Must be settled before publishing the code |

**Spec tasks included in 1.0**

| Task | Why in 1.0 |
|---|---|
| **T0** iCloud-ready schema | Before release there are no users, so the model can change **without any migration**. After 1.0 every change needs one |
| **T22** Skip while the app speaks | Without it, small roles are close to unusable |
| **T23** Jump to my next line | Same reason; small, high impact |
| **T9** Responsive bubble width | Tiny; needed for iPhone Duo and iPad |
| **T19** Accessibility baseline | Fills the Accessibility Nutrition Labels honestly; fixes before reviewers and users see issues |
| **T20** About screen (contact, credits, privacy) **without the tip jar** | Contact and privacy links; credits for samples and licence |
| **T1** Theme foundation (optional) | Cheap: accent colour + serif script text give the app an identity before the full theatre look |

### 7.2 Version 1.1 — "El escenario"

T2 curtains, T3 spotlight, T4 generated covers, T6 programme shelf, T7a
character colours, T8 curtain open/close, T27 hinge-driven curtain (Duo), T12 progress, T13 memory levels,
T26 resume.

### 7.3 Later

T5, T7b, T10, T11, T14–T18, T20 tip jar, T21 sharing, T24 scenes, T25
overview, iCloud sync (not yet specified).

## 8. Out of scope

- Android version (separate project).
- Importing scripts from PDF / OCR.
- Multi-user / remote rehearsal with other actors.
- Custom fonts or bitmap curtain textures (revisit only if the vector look
  is not convincing after T2).

## 9. Open questions

1. Catalog in dark "stage" or light "lobby" style? (decide in T1)
2. Applause/curtain sounds: record our own or use a CC0 source? Licence must
   be compatible with the open-source licence chosen for the repo.
3. Should the spotlight also exist in the script editor (preview mode)?
