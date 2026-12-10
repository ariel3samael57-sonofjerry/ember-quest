# Ember Quest Godot 3D v3/v5 — Audio Manifest

Generated 2026-12-10 (v3 set), extended 2026-12-10 (v5 music variety). All 41 files are **original procedural synthesis or derivatives of it** (Python stdlib: oscillators, FM chirps, filtered noise, plucked/pad synthesis; encoded with ffmpeg libvorbis). No third-party samples are included, so there are no third-party license obligations; the set is released by its author under **CC0 1.0 (public domain dedication)** for Ember Quest use. The five v5 tracks are transformations of the v3 CC0 stems listed below (plus one procedurally generated pulse layer), so they carry the same CC0 dedication — no new license obligations.

Download attempts first: Kenney asset pages/zips (RPG Audio, Interface Sounds, Impact Sounds) returned HTTP 403 / JS-challenge responses to scripted download from this host, so per brief the set was synthesized instead of using unverifiable downloads. No Kevin MacLeod / CC-BY music is used, so no music credit is required.

Format: OGG Vorbis, 44100 Hz. SFX mono ~96 kbps; music/ambience stereo ~128 kbps. SFX peaks normalized to -3 dB (music -4 dB, ambience -6 dB peak, lower RMS by design), short fades on one-shots to avoid clicks. Loops are seamless by construction: ambience uses a 2.0 s tail-to-head crossfade wrap; music uses 0.75-1.0 s loop crossfade wraps over bar-quantized compositions whose chord progression returns to its starting chord.

Loop verification: measured waveform discontinuity at the loop boundary (abs(first-last sample)) per channel on the source WAVs and compared with the 99th-percentile sample-to-sample delta; all 5 loops pass (boundary delta below p99 delta on every channel; worst boundary 0.0085 vs p99 0.0267). All OGGs decode cleanly with ffmpeg (`-f null`).

Total: **41 files, 2.92 MiB** of OGG audio (v3: 36 files, 1.71 MB; v5 adds 5 music loops, 1.21 MiB). Budget: < 12 MB for the audio directory — met with room to spare.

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
| music_frost.ogg | Frost Hollow battle loop: icy, slower, sparkling (stereo) | Derivative of music_battle.ogg (v5, see below) | CC0 (derivative of CC0 original) | 41.77s | 401.4 KB | stereo |
| music_peak.ogg | Ember Peak battle loop: lower, bass-heavy, driving (stereo) | Derivative of music_battle.ogg (v5, see below) | CC0 (derivative of CC0 original) | 36.39s | 252.3 KB | stereo |
| music_citadel.ogg | Obsidian Citadel battle loop: darkest, slow, cavernous (stereo) | Derivative of music_cavern.ogg (v5, see below) | CC0 (derivative of CC0 original) | 33.69s | 189.9 KB | stereo |
| music_boss.ogg | Boss battle loop: faster battle + low pulse train (stereo) | Derivative of music_battle.ogg + generated pulse (v5, see below) | CC0 (derivative of CC0 original) | 33.15s | 249.9 KB | stereo |
| music_map.ogg | World-map theme: calm, softened title variant (stereo) | Derivative of music_title.ogg (v5, see below) | CC0 (derivative of CC0 original) | 31.80s | 149.9 KB | stereo |

## v5 music variety (2026-12-10)

Per-area battle music so Frost, Peak, and Citadel no longer reuse the glade/cavern loops, plus a dedicated boss loop and a calm map theme. Each track was derived from a v3 CC0 stem with ffmpeg, then loop-wrapped in Python (1.0 s tail-to-head crossfade, same method as the v3 loops), peak-normalized to -3 dB, and encoded as OGG Vorbis at a 96 kbps target (libvorbis VBR lands at 39–79 kbps actual on this material), 44100 Hz stereo. Loop verification reused the v3 boundary test on the finished WAVs — boundary delta / p99 delta: frost 0.63, peak 0.18, citadel 0.16, boss 0.40, map 0.06 (all < 1.0 = pass) — and every OGG decodes cleanly with ffmpeg (`-f null`). Selection/crossfade logic lives in `music_v5.gd`; headless coverage in `test_v5_music.gd` (75 checks).

| File | Source stem | Derivation (ffmpeg chain, then Python loop-wrap + normalize) |
|---|---|---|
| music_frost.ogg | music_battle.ogg | `rubberband=pitch=1.12246` (+2 semitones), `atempo=0.92`, `treble=g=6:f=6000` + 12 kHz shelf +3 dB (icy sparkle), `aecho=0.8:0.7:120:0.25` (short glacial slap) |
| music_peak.ogg | music_battle.ogg | `asetrate=44100*0.84090,aresample=44100` (-3 semitones), `atempo=1.24866` (net tempo 1.05), `bass=g=7:f=120`, `acompressor=threshold=-18dB:ratio=4:makeup=2` (distortion-lite glue), `treble=g=-2:f=8000` |
| music_citadel.ogg | music_cavern.ogg | `rubberband=pitch=0.74915` (-5 semitones), `atempo=0.90`, `lowpass=f=4500`, `treble=g=-8:f=5000`, `bass=g=4:f=100`, `aecho=0.8:0.75:260:0.30` (dark cavern echo) |
| music_boss.ogg | music_battle.ogg | `atempo=1.15`, `bass=g=5:f=110`, `acompressor=threshold=-16dB:ratio=3:makeup=2`; loop-wrapped, then mixed with a generated low pulse train (Python: 72 decaying 55/110/220 Hz bursts per loop, downbeat-accented every 4th, integer pulses per loop so the pulse itself loops seamlessly) |
| music_map.ogg | music_title.ogg | `atempo=0.95`, `lowpass=f=6000`, `treble=g=-3:f=6000`, `aecho=0.85:0.6:180:0.15`, `volume=-2dB` (calm, softened) |

License note: all five are mechanical transformations (pitch/tempo/EQ/echo/mix) of the v3 stems above, which are original procedural synthesis dedicated to the public domain under CC0 1.0 by their author; the derivatives inherit that CC0 status. No third-party material was introduced.

## Demo
- `~/workspace/ember-quest/godot3d-v3-audio-demo.ogg` — 20.00s stereo demo (235.7 KB, 160 kbps Vorbis), mixed in Python from the actual stems and encoded with ffmpeg: title music 0-4s, crossfade to battle music at 4-5s, then swing/hit/quick/crit, fireburst_charge+fireburst+explosion, per-enemy attacks (slime/goblin/wolf/warden), heal/potion/coin/golem_slam/levelup, victory jingle at 17s over ducked battle music with fade-out.

## Godot 4.7 import notes
- One-shots: import as AudioStreamOggVorbis, loop off.
- Loops (music_title, music_battle, music_cavern, music_frost, music_peak, music_citadel, music_boss, music_map, ambient_forest, ambient_cavern): enable loop in import settings (loop begin 0, loop end = full length) — files are pre-crossfaded for click-free looping. All ten `.import` files now carry `loop=true` (the five v5 imports were set after the first import pass, then re-imported).
- Suggested buses: SFX for one-shots, Music for music_*, Ambience for ambient_*.
