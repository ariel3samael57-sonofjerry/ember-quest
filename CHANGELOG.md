# Changelog

## 1.0.0-rc1
- First release-candidate stabilization pass; no new monetization or network dependencies.
- Save schema advances to `save_v10`; loading retains fallback support for `save_v9` through `save_v2`.
- Added defensive normalization for malformed local state: hero/enemy stats, quest progress, inventory counts, status timers, region identifiers, and probability settings are bounded.
- Added malformed-save recovery notice and preservation of a bounded diagnostic copy before starting a fresh state.
- Added regression tests for normalization, duplicate reward prevention, daily reward claim-once behavior, locked travel, and baseline release state.
- Added GitHub Actions CI to run unit tests and assemble a debug APK on JDK 17 / Android SDK 35.
- Added a release checklist covering migration, device smoke tests, APK signing hygiene, accessibility, and release gates.

## 0.9.0
- Added equipment ownership and slot-based equip/replace controls.
- Recalculated equipment bonuses when changing gear to avoid bonus stacking.
- Added story journal summary and explicit story chapter persistence.
