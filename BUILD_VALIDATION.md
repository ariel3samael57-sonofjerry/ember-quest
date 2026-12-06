# Build validation — Ember Quest 1.0.0-rc1

## Completed in this environment
- Source package assembled from v0.9.0 with release-candidate version metadata.
- Pure Kotlin core and state-normalization logic compiled with `kotlinc` (see local smoke result in this project package).
- Deterministic smoke checks exercised combat/progression invariants and malformed-state normalization.
- Android manifest XML parsed successfully.
- ZIP archive integrity checked after packaging.

## Not verified in this environment
- Full Gradle Android build and Jetpack Compose compilation.
- JUnit suite execution through Gradle.
- Android instrumentation tests on emulator/device.
- DataStore migration and malformed-save recovery on a real Android runtime.
- Signed APK installation, upgrade-install over v0.9.0, and release distribution.

## Reproducible local checks
1. Install JDK 17, Android SDK Platform 35 and Gradle 8.9.
2. Run `gradle clean testDebugUnitTest assembleDebug`.
3. Run `gradle assembleRelease` and inspect the candidate APK.
4. Run `connectedDebugAndroidTest` on a configured emulator/device.
5. Follow `RELEASE_CHECKLIST.md`; do not call the release verified until all required checks are recorded.

This ZIP does not include Gradle wrapper binaries or an APK. The GitHub Actions workflow installs Gradle 8.9 and builds the debug APK when run by GitHub Actions.
