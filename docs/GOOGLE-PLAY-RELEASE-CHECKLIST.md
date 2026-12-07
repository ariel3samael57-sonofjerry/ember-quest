# Ember Quest — Google Play Release Checklist

**Build:** 1.0.0-rc4 (versionCode 13) · **Date:** 2026-12-07
**Repo:** https://github.com/ariel3samael57-sonofjerry/ember-quest

## Already verified by Muse ✅

- [x] **Targets Android 16 / API 36** — `compileSdk = 36`, `targetSdk = 36` (meets Google Play's current target-API requirement). Confirmed in the built APK: `targetSdkVersion:'36'`, `compileSdkVersion='36'`.
- [x] **Still installs on your Doogee S200 X** — `minSdk = 24` (Android 7+), so Android 14 is covered. Your `isoToday()` crash fix for older Android versions is untouched.
- [x] **Toolchain updated for API 36** — Android Gradle Plugin 8.11.1, Kotlin 2.1.21, Gradle 8.13, build-tools 36.0.0. CI installs the Android 36 SDK.
- [x] **Edge-to-edge handled** — the game screen now pads for system bars (`WindowInsets.safeDrawing`), required behavior on Android 15/16. No game logic changed.
- [x] **Tests green** — 60/60 unit tests pass.
- [x] **Lint clean** — 0 errors, 12 warnings (all minor: deprecated `Divider` name, etc.).
- [x] **Release build works** — unsigned release APK and AAB both build. (Signing is your step below — Play needs your keystore.)
- [x] **16 KB page-size ready — no work needed.** The game ships two small native libraries from AndroidX (`libandroidx.graphics.path.so`, `libdatastore_shared_counter.so`). Every 64-bit copy has 16 KB (`0x4000`) LOAD-segment alignment, and `zipalign -c -P 16` verification passes on the release APK. Nothing to recompile or realign.
- [x] **CI proof** — GitHub Actions run [47820572401](https://github.com/ariel3samael57-sonofjerry/ember-quest/actions/runs/47820572401) green (3m48s): tests + build + lint passed, debug APK artifact uploaded (9.8 MB). Commit `c7bc84f`.

## Your steps, Adam (one sitting)

### 1. Device test on the Doogee S200 X (~10 min)
- [ ] Install `EmberQuest-1.0.0-rc4-debug.apk` (sent with this checklist).
- [ ] Launch: game opens, title shows **v1.0.0-rc4-debug**, no crash.
- [ ] Play 2–3 battles; claim a quest; temper gear in the Shop.
- [ ] Kill and relaunch the app — your save loads (hero level/gold intact).
- [ ] Check the top of the screen isn't hidden under the status bar, and the bottom isn't cut off (the edge-to-edge fix).
- [ ] If anything crashes: note the screen + what you tapped, and send it back.

### 2. Google Play submission (your developer account)
- [ ] Play Console → create the app (name: **Ember Quest**, game, free).
- [ ] Create your upload keystore if you don't have one yet (`keytool -genkeypair`), keep it backed up — losing it means you can't update the app. Enroll in Play App Signing when prompted.
- [ ] Build the signed AAB: `./gradlew bundleRelease` with your signing config, or sign the AAB Muse built (`app-release.aab`) — a signed bundle is required; the unsigned one can't be uploaded.
- [ ] Store listing: short + full description, screenshots (5 ready in the repo README), 512×512 icon, feature graphic.
- [ ] Data safety form: the game is fully offline, no accounts, no ads, no data collected — declare "no data collected/shared."
- [ ] Content rating questionnaire (fantasy combat, no blood/gambling → likely Everyone/PEGI 7 territory; answer honestly).
- [ ] Target audience + ads declaration: no ads.
- [ ] Upload the signed AAB to a testing track first (internal testing), install from Play on the Doogee, smoke-test once, then promote to production when happy.

## Notes
- This checklist covers a Play-submittable build configuration; final approval is Google's review decision.
- rc4 is still a release candidate — rename to 1.0.0 (versionCode 14) for the actual production upload if you want the store version clean. Say the word and Muse will bump it.
