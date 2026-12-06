# Ember Quest

[![Android CI](https://github.com/ariel3samael57-sonofjerry/ember-quest/actions/workflows/android.yml/badge.svg)](https://github.com/ariel3samael57-sonofjerry/ember-quest/actions/workflows/android.yml)

**Ember Quest** is an offline, single-player fantasy RPG for Android, built with Kotlin and Jetpack Compose. Play as Ash the Wanderer, battle through four regions, complete branching quests, defeat rotating bosses, craft equipment, and build your hero—without an account, ads, or a network connection.

> **Current status:** `1.0.0-rc3` is in device testing. The automated test suite and CI build are green; final 1.0.0 release still depends on on-device smoke testing.

## Screenshots

| Boss battle | World map | Quest journal |
|---|---|---|
| ![Boss battle](docs/screenshots/boss-battle.png) | ![World map](docs/screenshots/world-map.png) | ![Quest journal](docs/screenshots/quest-journal.png) |

| Skill tree | Camp trader |
|---|---|
| ![Skill tree](docs/screenshots/skill-tree.png) | ![Camp trader](docs/screenshots/camp-trader.png) |

## Gameplay

- **Turn-based combat** with Attack, Defend, Quick Strike, Fireburst, Evasive Roll, and potions.
- **Four regions:** Ashen Glade, Whispering Caves, Ember Ridge, and Obsidian Citadel.
- **Four enemy families and three rotating bosses**, each boss with a signature move.
- **Two story chapters** plus a permanent Crystal Trail / Ashen Oath branch choice.
- **Ten quests** with prerequisites, claim-once rewards, and a daily reward.
- **Character progression:** levels, skill points, four skills with three ranks each, equipment upgrades, and repeatable gear tempering.
- **Crafting and rare drops** tied to enemy families and boss victories.
- **Accessibility options:** large text, high contrast, sound toggle, and adjustable critical-hit/dodge probabilities.

## Offline by design

Ember Quest does not require an account or network access. The Android manifest requests no `INTERNET` permission, and the current build contains no connected ads, subscriptions, or real-money billing.

Progress is stored locally with Android DataStore. The save system:

- Uses schema `save_v10`, with fallback loading from `save_v9` through `save_v2`.
- Normalizes malformed hero, enemy, quest, inventory, region, and probability values.
- Preserves a bounded diagnostic copy of an unparseable save before fresh-state recovery.
- Surfaces save-write failures in the UI instead of silently discarding progress.

## Try the release candidate

The current test build is a **debug APK**, not a signed Play Store release.

- Android 7.0 / API 24 or newer is required.
- A CI-built APK is uploaded as the `ember-quest-debug-apk` artifact by the [Android workflow](https://github.com/ariel3samael57-sonofjerry/ember-quest/actions/workflows/android.yml).
- Android may ask you to allow installation from your browser or file manager. Only install APKs from sources you trust.

The rc3 changes and verification results are summarized in [the rc3 release notes](docs/releases/1.0.0-rc3.md).

## Build from source

Requirements:

- JDK 17
- Android SDK Platform 35
- Android Gradle Plugin 8.7.3
- Gradle wrapper 8.9 (included)

Run the unit tests, build the debug APK, and run Android lint:

```bash
./gradlew testDebugUnitTest assembleDebug lint
```

The debug APK is written to:

```text
app/build/outputs/apk/debug/app-debug.apk
```

The debug variant uses application ID `com.emberquest.game.debug`, so it can be installed alongside a future release build.

## Verification

For `1.0.0-rc3`:

- Unit tests: **60/60 passing**
- Engine playthrough harness: **1,048 checks, 0 failures**
- Save migration from v0.9 to rc3: **passing**
- Android lint: **0 errors**
- GitHub Actions: **green**

On-device testing remains the release gate for 1.0.0. See [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

## Report a bug

Please include:

```text
Device / Android version:
Screen:
What you tapped:
What happened:
What you expected:
```

Screenshots and the exact build version help. Do not post save files or personal information in a public issue.

## Project notes

- [Changelog](CHANGELOG.md)
- [Release checklist](RELEASE_CHECKLIST.md)
- [Build validation](BUILD_VALIDATION.md)
- [Monetization plan](docs/MONETIZATION_PLAN.md)

No open-source license has been selected for this repository yet.
