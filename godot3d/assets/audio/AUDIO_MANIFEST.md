# Ember Quest Godot 3D v3 — Audio Manifest

Generated 2026-12-10. All 36 files are **original procedural synthesis** (Python stdlib: oscillators, FM chirps, filtered noise, plucked/pad synthesis; encoded with ffmpeg libvorbis). No third-party samples are included, so there are no third-party license obligations; the set is released by its author under **CC0 1.0 (public domain dedication)** for Ember Quest use.

Download attempts first: Kenney asset pages/zips (RPG Audio, Interface Sounds, Impact Sounds) returned HTTP 403 / JS-challenge responses to scripted download from this host, so per brief the set was synthesized instead of using unverifiable downloads. No Kevin MacLeod / CC-BY music is used, so no music credit is required.

Format: OGG Vorbis, 44100 Hz. SFX mono ~96 kbps; music/ambience stereo ~128 kbps. SFX peaks normalized to -3 dB (music -4 dB, ambience -6 dB peak, lower RMS by design), short fades on one-shots to avoid clicks. Loops are seamless by construction: ambience uses a 2.0 s tail-to-head crossfade wrap; music uses 0.75-1.0 s loop crossfade wraps over bar-quantized compositions whose chord progression returns to its starting chord.

Loop verification: measured waveform discontinuity at the loop boundary (abs(first-last sample)) per channel on the source WAVs and compared with the 99th-percentile sample-to-sample delta; all 5 loops pass (boundary delta below p99 delta on every channel; worst boundary 0.0085 vs p99 0.0267). All OGGs decode cleanly with ffmpeg (`-f null`).

Total: **36 files, 1.71 MB** (budget < 8 MB).

| File | Description | Source | License | Duration | Size | Channels |
|---|---|---|---|---|---|---|
| swing.ogg | Sword whoosh (band-swept noise) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.32s | 7.3 KB | mono |
| hit.ogg | Metallic thunk (sub thump + metal partials) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.24s | 6.3 KB | mono |
| crit.ogg | Metallic sting + heavy impact | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.42s | 7.2 KB | mono |
| quick.ogg | Double whoosh, two quick swishes | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.34s | 7.4 KB | mono |
| fireburst_charge.ogg | Rising fire charge (0.3s) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.32s | 7.3 KB | mono |
| fireburst.ogg | Fire launch whoosh | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.42s | 7.6 KB | mono |
| explosion.ogg | Fire explosion boom | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.70s | 11.1 KB | mono |
| evade.ogg | Cloth rustle + dash whoosh | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.28s | 6.6 KB | mono |
| defend.ogg | Shield block clank | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.26s | 6.4 KB | mono |
| potion.ogg | Cork pop + liquid gulps | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.55s | 9.5 KB | mono |
| heal.ogg | Soft magical chime arpeggio (C-E-G-C) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.72s | 7.3 KB | mono |
| hero_hurt.ogg | Short grunt + thud | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.28s | 8.0 KB | mono |
| levelup.ogg | Rising sparkle fanfare arpeggio | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 1.05s | 10.3 KB | mono |
| coin.ogg | Coin pickup two-ping jingle | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.35s | 5.8 KB | mono |
| slime_splat.ogg | Wet slime splat | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.35s | 7.5 KB | mono |
| goblin_stab.ogg | Goblin screech + stab impact | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.40s | 8.2 KB | mono |
| wolf_bite.ogg | Wolf snarl + bite crunch | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.45s | 9.1 KB | mono |
| warden_zap.ogg | Magic zap sweep + sparkle | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.38s | 7.5 KB | mono |
| imp_cackle.ogg | Imp cackle (4 chirps) + zap | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.55s | 10.5 KB | mono |
| golem_slam.ogg | Heavy stone slam | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.60s | 9.6 KB | mono |
| slime_death.ogg | Slime splat deflate | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.55s | 9.4 KB | mono |
| goblin_death.ogg | Goblin screech fall + thud | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.50s | 9.2 KB | mono |
| wolf_death.ogg | Wolf yelp/whine | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.55s | 6.9 KB | mono |
| warden_death.ogg | Crystal shatter + magic dissolve | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.65s | 11.1 KB | mono |
| imp_death.ogg | Imp poof + falling chirp | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.45s | 8.1 KB | mono |
| golem_death.ogg | Stone crumble + rumble | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.75s | 12.9 KB | mono |
| click.ogg | UI tap click | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.08s | 4.8 KB | mono |
| ui_confirm.ogg | UI confirm two-note rise | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.22s | 5.0 KB | mono |
| ui_back.ogg | UI back two-note fall | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 0.22s | 4.8 KB | mono |
| victory.ogg | Triumphant jingle | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 2.10s | 14.6 KB | mono |
| defeat.ogg | Low descending tone | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 1.30s | 17.1 KB | mono |
| music_title.ogg | Calm adventurous title loop (C-G-Am-F pads + plucked melody, stereo) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 31.00s | 134.5 KB | stereo |
| music_battle.ogg | Driving A-minor battle loop (pads, bass, arpeggio, soft ticks, stereo) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 39.25s | 300.5 KB | stereo |
| music_cavern.ogg | Darker D-minor cavern battle loop (low pads, sparse arpeggio, drips, stereo) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 31.00s | 180.1 KB | stereo |
| ambient_forest.ogg | Forest loop: wind, leaves, FM bird chirps (stereo) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 30.00s | 434.6 KB | stereo |
| ambient_cavern.ogg | Cavern loop: low rumble + echoing drips (stereo) | Procedurally synthesized (original) | CC0 / public-domain dedication by author (original work, no third-party samples) | 30.00s | 432.9 KB | stereo |

## Demo
- `~/workspace/ember-quest/godot3d-v3-audio-demo.ogg` — 20.00s stereo demo (235.7 KB, 160 kbps Vorbis), mixed in Python from the actual stems and encoded with ffmpeg: title music 0-4s, crossfade to battle music at 4-5s, then swing/hit/quick/crit, fireburst_charge+fireburst+explosion, per-enemy attacks (slime/goblin/wolf/warden), heal/potion/coin/golem_slam/levelup, victory jingle at 17s over ducked battle music with fade-out.

## Godot 4.7 import notes
- One-shots: import as AudioStreamOggVorbis, loop off.
- Loops (music_title, music_battle, music_cavern, ambient_forest, ambient_cavern): enable loop in import settings (loop begin 0, loop end = full length) — files are pre-crossfaded for click-free looping.
- Suggested buses: SFX for one-shots, Music for music_*, Ambience for ambient_*.
