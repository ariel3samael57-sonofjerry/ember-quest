# Ember Quest Android — 1.0.0-rc1

Offline single-player fantasy RPG built with Kotlin and Jetpack Compose. This is a **release candidate source project**, not a prebuilt or signed APK.

## Release candidate highlights
- Defensive normalization of loaded game state and malformed inventory/quest/stat values.
- Save key `save_v10`, with legacy fallback loading from `save_v9` through `save_v2`.
- Malformed-save warning and a bounded local diagnostic backup before fresh-state recovery.
- Existing gameplay retained: four regions, branching quests, story encounters, boss rotation, skill tree, active abilities, status effects, crafting, daily rewards, equipment swapping/upgrades, accessibility options, and local DataStore saves.
- Regression tests expanded for state normalization, combat/reward invariants, and progression safeguards.
- GitHub Actions workflow runs unit tests and assembles a debug APK on pushes and pull requests.

## Requirements
- Android Studio
- JDK 17
- Android SDK Platform 35
- Android Gradle Plugin 8.7.3 / Gradle 8.9

## Build and test
From this directory in a terminal with Gradle 8.9 available:

```bash
gradle clean testDebugUnitTest assembleDebug
```

Debug APK output: `app/build/outputs/apk/debug/app-debug.apk` (debug application ID has a `.debug` suffix).

For a release candidate build:

```bash
gradle testDebugUnitTest assembleRelease
```

The release variant is intentionally not minified in this candidate. Signing and distribution should be performed only on a trusted workstation; never commit a keystore or credentials. See [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

## Local save and recovery
Saves are stored locally with Android DataStore; no cloud save, login, ads, or real-money billing is connected. If a save payload cannot be parsed, the app preserves a diagnostic copy under the local `save_corrupt_backup` preference (up to 100 KB) and shows a recovery notice before starting a fresh state. This is best-effort recovery, not a replacement for device backups.

## Validation status
The pure Kotlin game core can be compiled separately with `kotlinc`. Full Gradle/Compose compilation, JUnit execution, instrumentation tests, migration on-device, and signed APK testing must pass on a configured Android build machine before the release candidate can be considered verified. See `BUILD_VALIDATION.md` and `RELEASE_CHECKLIST.md`.
