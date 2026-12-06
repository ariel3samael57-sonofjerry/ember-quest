# Ember Quest 1.0.0 Release Checklist

This checklist is intentionally conservative. A successful source compilation alone is not a release sign-off.

## Current candidate: 1.0.0-rc3

### Build identity

- [x] Confirm `versionCode = 12` and `versionName = "1.0.0-rc3"` in `app/build.gradle.kts`.
- [x] Build with JDK 17, Android SDK Platform 35, Android Gradle Plugin 8.7.3, Gradle 8.9.
- [x] Run `./gradlew testDebugUnitTest assembleDebug lint`.
- [x] Confirm GitHub Actions is green for the candidate commit.
- [ ] Run `assembleRelease` and inspect the output before signing/distribution.
- [ ] Create a signed APK/AAB only on a trusted workstation; never commit keystore files or passwords.

### Automated verification

- [x] Unit tests pass: 60/60.
- [x] Engine playthrough harness passes: 1,048 checks, 0 failures.
- [x] v0.9 → rc3 save migration passes in the automated harness.
- [x] Android lint reports 0 errors.
- [ ] Record instrumentation-test results on a device or emulator.

### Device smoke tests

- [ ] Install fresh on an API 24+ supported device/emulator and on API 35.
- [ ] Confirm the header shows `v1.0.0-rc3-debug`.
- [ ] Complete the tutorial, one regular encounter, one boss, and both story chapters.
- [ ] Verify all four regions and locked-region guards.
- [ ] Verify quest prerequisites, branching, claim-once rewards, and daily reward behavior.
- [ ] Verify Slime Hunter progress counts before First Blood is claimed.
- [ ] Verify potion purchase/use, skill rank caps, ability cooldowns, status effects, and boss rotation.
- [ ] Verify crafting, rare drops, equipment ownership, repeated swapping, upgrades, and gear tempering.
- [ ] Confirm tempering bonuses persist after an app restart.
- [ ] Upgrade-install over v0.9.0 without clearing app data; confirm save migration.
- [ ] Test malformed-save recovery; verify the diagnostic backup is preserved and a new save can be written.
- [ ] Rotate the device and background/resume during battle; confirm no progress loss or crash.
- [ ] Test large text, high contrast, audio toggle, small-screen layout, and accessibility labels.
- [ ] Verify no network, ad, billing, or account dependency is required for offline gameplay.

### Release decision

- [ ] No known blocker bugs; all device tests above recorded as pass/fail with device and build details.
- [x] Update changelog and README for rc3.
- [ ] Produce SHA-256 checksums for the final signed APK/AAB and source ZIP.
- [ ] If any required test is unrun or fails, keep the build labelled release candidate.
