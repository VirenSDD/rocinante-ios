# App Store listing (R10)

Text and answers for App Store Connect, version 1.0. Primary language:
Spanish (Spain). Character limits are Apple's.

## Text

**Name** (30)

```
Rocinante: ensaya tu papel
```

**Subtitle** (30)

```
Memoriza tus líneas de teatro
```

**Promotional text** (170, editable without a new review)

```
Elige tu personaje y ensaya cuando quieras: Rocinante lee las réplicas de los demás y escucha las tuyas. Sin cuentas, sin anuncios y sin conexión.
```

**Keywords** (100; words in the name and subtitle already count)

```
actor,actriz,guion,ensayo,obra,escena,diálogo,memorizar,réplica,texto,casting,drama,personaje,audio
```

**Description** (4000)

```
¿No tienes con quién ensayar? Rocinante te da la réplica.

Elige un guion y el personaje que interpretas. La app lee en voz alta las líneas de los demás y, cuando te toca, te escucha y comprueba que dices la tuya.

TU TURNO, A TU RITMO
• Rocinante compara lo que dices con el guion y tolera pequeños despistes.
• Si algo no cuadra, te muestra lo que ha entendido y puedes repetir la línea.
• ¿Te atascas? Salta la línea y sigue.

TAMBIÉN PARA PAPELES PEQUEÑOS
Con «Ir a mi siguiente intervención» llegas directamente a la réplica anterior a tu línea, sin esperar a que pase toda la escena.

TUS PROPIOS GUIONES
Crea y edita guiones con todos los personajes que necesites y cambia el orden de las líneas cuando quieras.

PRIVADA DE VERDAD
• Sin cuentas, sin anuncios y sin seguimiento.
• El reconocimiento de voz se hace en tu dispositivo: tu voz no se envía a ningún sitio.
• Funciona sin conexión.

PARA EMPEZAR
Incluye una escena adaptada del Quijote, con los molinos y el vizcaíno, y seis personajes para elegir.

Rocinante es gratuita y de código abierto.

El reconocimiento de voz y las voces dependen de los idiomas disponibles en tu dispositivo.
```

**What's new:** not shown for a first version.

## Links

| Field | Value |
|---|---|
| Support URL | https://virensdd.github.io/rocinante-ios/ |
| Marketing URL | (optional, leave empty) |
| Privacy policy URL | https://virensdd.github.io/rocinante-ios/privacy.html |

## Answers

| Field | Answer | Why |
|---|---|---|
| Category | Education; secondary: Entertainment | Learning lines is study; confirm it suits you |
| Price | Free, no in-app purchases | The tip jar is not in 1.0 |
| App Privacy | Data Not Collected | No network access, on-device recognition |
| Encryption | None needed | `ITSAppUsesNonExemptEncryption = NO` |
| Age rating | "None" for every content question, except mild fantasy or cartoon violence: judge the Quijote battle scene yourself | Scripts are the user's own and never shared |
| Content rights | No third-party content | Public-domain Cervantes, own adaptation |
| DSA trader status | Your decision; the spec plans "non-trader" | No monetisation |
| Mac and Apple Vision Pro | Untick availability | Not tested there (R5) |
| Accessibility labels | See `accessibility.md` | Leave VoiceOver, Voice Control and Reduced Motion unclaimed until checked by hand |

## Notes for App Review

```
Rocinante helps actors rehearse. No account is needed.

To try it: choose "Sancho Panza" in the bundled Don Quijote script and allow the microphone and speech recognition. The app reads the other characters' lines aloud. Tap "Ir a mi siguiente intervención" to jump to the cue before Sancho's line. When "Te escucho" appears, say "¿Qué gigantes?" in Spanish, or tap "Saltar" to skip it.

Speech recognition runs only on the device (requiresOnDeviceRecognition), so Spanish dictation must be available on it. The app makes no network requests.
```

## Screenshots

In `docs/app-store/`: 6.9" iPhone (1320 × 2868) and 13" iPad (2064 × 2752).
`AppStoreScreenshots` takes them with scripted speech; normal test runs skip it.

```
TEST_RUNNER_SCREENSHOTS=1 xcodebuild test -project rocinante.xcodeproj \
  -scheme rocinante -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' \
  -only-testing:rocinanteUITests/AppStoreScreenshots -resultBundlePath shots.xcresult
xcrun xcresulttool export attachments --path shots.xcresult --output-path shots
```
