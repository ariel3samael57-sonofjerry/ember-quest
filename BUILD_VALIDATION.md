# Build validation — Ember Quest 1.0.0-rc3

## Verified

- Full Gradle Android build and Jetpack Compose compilation succeed.
- Unit tests pass through Gradle: **60/60**.
- Android lint reports **0 errors**.
- Debug APK assembly succeeds locally and in GitHub Actions.
- Engine playthrough harness passes: **1,048 checks, 0 failures**.
- Automated v0.9 → rc3 save-migration checks pass.
- Android manifest requests no `INTERNET` permission.
- GitHub Actions uploads the debug APK and test reports as workflow artifacts.

## Still required before 1.0.0

- Android instrumentation tests on an emulator or physical device.
- DataStore migration and malformed-save recovery on a real Android runtime.
- Fresh-install and upgrade-install smoke tests.
- Rotation, background/resume, accessibility, and full story/boss playthroughs on device.
- Signed release APK/AAB production and final checksum recording.

## Reproduce the automated checks

1. Install JDK 17 and Android SDK Platform 35.
2. Run:

   ```bash
   ./gradlew testDebugUnitTest assembleDebug lint
   ```

3. Inspect the debug APK at `app/build/outputs/apk/debug/app-debug.apk`.
4. With a device or emulator connected, run:

   ```bash
   ./gradlew connectedDebugAndroidTest
   ```

5. Complete `RELEASE_CHECKLIST.md`; do not call the release verified until the device checks are recorded.

The repository includes the Gradle wrapper. Signing keys and credentials must never be committed.
