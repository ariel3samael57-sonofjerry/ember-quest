# Ember Quest 1.0.0 Release Candidate Checklist

This checklist is intentionally conservative. A successful source compilation alone is not a release sign-off.

## Build identity
- [ ] Confirm `versionCode = 10` and `versionName = "1.0.0-rc1"` in `app/build.gradle.kts`.
- [ ] Build with JDK 17, Android SDK Platform 35, Android Gradle Plugin 8.7.3, Gradle 8.9.
- [ ] Run `gradle clean testDebugUnitTest assembleDebug`.
- [ ] Run `gradle assembleRelease` and inspect the output before signing/distribution.
- [ ] Create a signed APK only on a trusted workstation; never commit keystore files or passwords.

## Regression tests
- [ ] New-player tutorial, combat, victory, defeat, recovery, and continue flow.
- [ ] All four regions and locked-region guards.
- [ ] Quest prerequisites, branching, claim-once rewards, and daily reward claim-once behavior.
- [ ] Potion purchase/use, skill rank caps, active ability cooldowns, status effects, and boss rotation.
- [ ] Crafting material/currency consumption, rare drops, equipment ownership, repeated swapping, and upgrade bonuses.
- [ ] Save migration from v0.2.0 through v0.9.0; verify chapter, inventory, settings, and equipment ownership.
- [ ] Malformed-save recovery; verify the diagnostic backup is preserved and a new save can be written.
- [ ] Large text/high contrast settings, audio toggle, small screen layout, and accessibility labels.

## Device smoke tests
- [ ] Install fresh on API 24+ supported device/emulator and on API 35.
- [ ] Upgrade-install over v0.9.0 without clearing app data; confirm save migration.
- [ ] Rotate device/background/resume; confirm no progress loss or crash.
- [ ] Play at least one complete regular encounter, one boss, and each story chapter.
- [ ] Verify no network, ad, billing, or account dependency is required for offline gameplay.

## Release decision
- [ ] No known blocker bugs; all tests above recorded as pass/fail with device and build details.
- [ ] Update changelog and README; produce SHA-256 checksum for the final APK and ZIP.
- [ ] If any required test is unrun or fails, keep the build labelled release candidate.
