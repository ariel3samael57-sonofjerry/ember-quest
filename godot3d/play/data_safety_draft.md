# Ember Quest — Play Data Safety Draft (Play Console form)

Status: DRAFT for Adam's review. Game: `com.emberquest.game`, offline
single-player turn-based 3D RPG. Bottom line: **the app collects no user
data and shares no user data** — the form should be answered accordingly,
which makes Play display "No data collected / No data shared" on the store
listing.

## Form answers

| Play Console question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **No** |
| Data types collected (location, personal info, financial, health, messages, photos, audio, files, app activity, web browsing, app info/performance, device IDs) | **None — all unchecked** |
| Data shared with third parties | **None** |
| Is all user data encrypted in transit? | Not applicable — no data is transmitted. (If the form forces a choice after "No" above, these follow-ups are skipped.) |
| Do you provide a way for users to request data deletion? | Not applicable — no account, no collected data. Uninstalling the app removes its local save files. |
| Does your app allow users to create an account? | **No** |
| Third-party SDKs that collect data | **None** — no analytics, ads, crash-reporting, or social SDKs. The only runtime is the Godot engine itself. |

## Evidence backing these answers (verify again on the release AAB)

1. **Zero permissions.** `aapt2 dump permissions` on the v3 APK
   (`com.emberquest.godot3d.debug`, same engine/project) lists no
   `uses-permission` entries at all — no INTERNET, no location, no storage.
   The app physically cannot transmit data. Coordinator: re-run on the
   signed release build before submission (command in
   release_preset_draft.cfg).
2. **Local-only saves.** Game progress and accessibility settings are JSON
   files in the app's private `user://` directory. They never leave the
   device and are removed on uninstall (`retain_data_on_uninstall=false`).
3. **No network code.** No HTTP requests, no accounts, no leaderboards, no
   cloud saves, no ads, no in-app purchases in the codebase.

## Caveats Adam should know

- The declaration covers the app as built. If a future version adds
  analytics, ads, Play Games services, or cloud saves, the Data Safety form
  and privacy policy must be updated **before** that version ships.
- Play requires a privacy policy URL for apps in the Families program and
  recommends one generally; Ember Quest will provide one anyway
  (privacy_policy_draft.md in this folder) — it states the same no-data
  position.
- IP addresses: since the app makes no network connections, it does not
  collect IP addresses either. (Downloading the app from Play is Google's
  data handling, covered by Google's policies, not the app's declaration.)
