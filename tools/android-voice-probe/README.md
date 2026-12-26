# Prueba de voz en Android

App desechable para saber si el reconocimiento de voz del propio móvil sigue
un guion en español **sin conexión**, antes de pasar Rocinante a KMP.

- `core`: comparación de palabras (port de `WordMatchComparisonService`) e informe. Se prueba sin SDK de Android.
- `app`: reconocimiento en el dispositivo, voces es-ES y seis líneas del Quijote. Android 14 o posterior.

```bash
./gradlew :core:test
./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -s VOZ
```

## Cómo probar

1. Abre la app y mira si «instalados» incluye es-ES. Si no, descárgalo desde el botón.
2. Pon el **modo avión**.
3. Di cada línea una vez con «Escuchar mi línea» y otra con «Darme la réplica y escuchar».
4. Comparte los resultados.

## Qué decide

Vale para Rocinante si, en modo avión, se aceptan al menos 10 de los 12
intentos bien dichos, las líneas largas no se cortan en las pausas y el
resultado llega en unos 2 segundos (incluye el silencio de 1,5 s).

## Estado (26 dic 2026)

- `core`: 10 tests en verde.
- `app`: escrita, **sin compilar todavía** (el Mac no tiene el SDK de Android).
  Falta compilarla, instalarla en el realme GT 2 Pro (Android 14) y pasar la prueba.
- Usa las mismas versiones que Clarín: Gradle 9.9.4, AGP 9.5.3, Kotlin 2.5.0, `compileSdk` 37.
- Si Gradle no encuentra el SDK, define `ANDROID_HOME` o crea `local.properties` con `sdk.dir`.
