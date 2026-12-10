# Ember Quest — Godot 3D Prototype Assets (Ashen Glade)

All assets are **CC0 1.0 Universal** (public domain dedication). No attribution is
legally required; authors are credited here as a courtesy and for traceability.
Gathered 2026-12-10. Total asset size: **5.94 MB** (budget: < 25 MB).

All character/prop files are standard glTF 2.0 binary (`.glb`), importable by
Godot 4 directly. No Draco/meshopt/KTX2 compression is used. Kenney props use
`KHR_materials_unlit` with vertex/material colours (no texture files needed).
Animation names and triangle counts below were parsed from each GLB's JSON chunk.

## Characters (`assets/`)

### hero.glb — Knight (hero)
- **Source pack:** KayKit Character Pack: Adventurers 1.0
- **Author:** Kay Lousberg (KayKit) — kaylousberg.com
- **License:** CC0 1.0 — license text kept at `assets/LICENSE-KayKit-CC0.txt`
- **Source URL:** https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0
  (file: `addons/kaykit_character_pack_adventures/Characters/gltf/Knight.glb`,
  commit `672074b73ba276876a19e8816ecdc5241817ab47`; pack page:
  https://kaylousberg.itch.io/kaykit-adventurers)
- **Size / triangles:** 3,659,532 bytes / 6,952 tris, 1 skin, embedded texture
- **Animations (76):** Idle, Walking_A, Walking_B, Walking_Backwards, Walking_C,
  Running_A, Running_B, Running_Strafe_Left, Running_Strafe_Right,
  1H_Melee_Attack_Chop, 1H_Melee_Attack_Slice_Diagonal,
  1H_Melee_Attack_Slice_Horizontal, 1H_Melee_Attack_Stab,
  2H_Melee_Attack_Chop, 2H_Melee_Attack_Slice, 2H_Melee_Attack_Spin,
  2H_Melee_Attack_Spinning, 2H_Melee_Attack_Stab, 2H_Melee_Idle,
  Dualwield_Melee_Attack_Chop, Dualwield_Melee_Attack_Slice,
  Dualwield_Melee_Attack_Stab, Unarmed_Melee_Attack_Kick,
  Unarmed_Melee_Attack_Punch_A, Unarmed_Melee_Attack_Punch_B, Unarmed_Idle,
  Unarmed_Pose, Block, Block_Attack, Block_Hit, Blocking, Dodge_Backward,
  Dodge_Forward, Dodge_Left, Dodge_Right, Hit_A, Hit_B, Death_A, Death_A_Pose,
  Death_B, Death_B_Pose, Jump_Start, Jump_Idle, Jump_Land, Jump_Full_Short,
  Jump_Full_Long, Spellcast_Long, Spellcast_Raise, Spellcast_Shoot,
  Spellcasting, Throw, Interact, PickUp, Use_Item, Cheer,
  1H_Ranged_Aiming, 1H_Ranged_Reload, 1H_Ranged_Shoot, 1H_Ranged_Shooting,
  2H_Ranged_Aiming, 2H_Ranged_Reload, 2H_Ranged_Shoot, 2H_Ranged_Shooting,
  Sit_Chair_Down, Sit_Chair_Idle, Sit_Chair_Pose, Sit_Chair_StandUp,
  Sit_Floor_Down, Sit_Floor_Idle, Sit_Floor_Pose, Sit_Floor_StandUp,
  Lie_Down, Lie_Idle, Lie_Pose, Lie_StandUp, T-Pose
- **Battle mapping:** idle=`Idle`, attack=`1H_Melee_Attack_Chop` (or Slice/Stab),
  hit=`Hit_A`/`Hit_B`, death=`Death_A`, block=`Blocking`/`Block_Hit`
- **Equipment note:** sword + shield meshes are attached as separate nodes
  (`1H_Sword`, `2H_Sword`, `1H_Sword_Offhand`, `Badge_Shield`,
  `Rectangle_Shield`, `Round_Shield`, `Spike_Shield`, plus `Knight_Helmet`,
  `Knight_Cape`). Multiple variants ship visible in one file — scene code
  should hide the unused variants (e.g. keep `1H_Sword` + one shield).

### slime.glb — Slime (Moss Slime)
- **Source pack:** Quaternius Animated Monsters (MonsterArmature series)
- **Author:** Quaternius — quaternius.com
- **License:** CC0 1.0
- **Source URL:** https://quaternius.com (pack family; file retrieved as the
  CC0 GLB export vendored in the open-source Rogue Gauntlet repo:
  https://github.com/arabold/rogue-gauntlet, `assets/quaternius-monsters/slime-enemy.glb`,
  commit `65b86afcb60d492d84eb954fbfd2c1c0b161e0d8`)
- **Size / triangles:** 159,796 bytes / 1,968 tris, 3 skins
- **Animations (10):** MonsterArmature|Idle, MonsterArmature|Walk,
  MonsterArmature|Bite_Front, MonsterArmature|Bite_InPlace,
  MonsterArmature|HitRecieve, MonsterArmature|Death, MonsterArmature|Jump,
  MonsterArmature|Dance, MonsterArmature|Yes, MonsterArmature|No
- **Battle mapping:** idle=`MonsterArmature|Idle`, attack=`MonsterArmature|Bite_Front`,
  hit=`MonsterArmature|HitRecieve`, death=`MonsterArmature|Death`
  (Godot animation names keep the `|` prefix; reference them verbatim or
  rename on import.)

### goblin.glb — Orc (fills the goblin/orc enemy slot)
- **Source pack:** Quaternius RPG/Monster characters (CharacterArmature series)
- **Author:** Quaternius — quaternius.com
- **License:** CC0 1.0
- **Source URL:** https://quaternius.com (file retrieved as the CC0 GLB export
  vendored in https://github.com/arabold/rogue-gauntlet,
  `assets/quaternius-monsters/orc.glb`, commit `65b86afcb60d492d84eb954fbfd2c1c0b161e0d8`)
- **Size / triangles:** 512,984 bytes / 7,344 tris, 2 skins
- **Animations (14):** CharacterArmature|Idle, CharacterArmature|Walk,
  CharacterArmature|Run, CharacterArmature|Punch, CharacterArmature|Weapon,
  CharacterArmature|HitReact, CharacterArmature|Death, CharacterArmature|Jump,
  CharacterArmature|Jump_Idle, CharacterArmature|Jump_Land,
  CharacterArmature|Duck, CharacterArmature|Wave, CharacterArmature|Yes,
  CharacterArmature|No
- **Battle mapping:** idle=`CharacterArmature|Idle`, attack=`CharacterArmature|Weapon`
  (or `Punch`), hit=`CharacterArmature|HitReact`, death=`CharacterArmature|Death`
- **Note:** a true Quaternius "Goblin" exists in the Ultimate RPG Characters
  pack, but its direct download is gated behind a Google Drive flow; the Orc
  is the closest CC0 substitute with a full idle/attack/hit/death set. The
  filename stays `goblin.glb` per the workstream spec.

### wolf.glb — Wolf
- **Source pack:** Quaternius Ultimate Animated Animal Pack
- **Author:** Quaternius — quaternius.com
- **License:** CC0 1.0
- **Source URL:** https://quaternius.com/packs/ultimateanimatedanimals.html
  (GLB via the creator's Poly Pizza mirror: https://poly.pizza/m/P1gU3Qkr9r,
  file https://static.poly.pizza/f1d12388-e39b-4157-b32a-646a1d089fc4.glb)
- **Size / triangles:** 986,712 bytes / 1,962 tris, 1 skin
- **Animations (24; 12 unique clips, each duplicated with/without the
  `AnimalArmature|` prefix):** Idle, Idle_2, Idle_2_HeadLow, Walk, Gallop,
  Gallop_Jump, Jump_ToIdle, Attack, Death, Eating, Idle_HitReact_Left,
  Idle_HitReact_Right
- **Battle mapping:** idle=`Idle`, attack=`Attack`, hit=`Idle_HitReact_Left`,
  death=`Death`, move=`Gallop`

### warden_mage.glb — KayKit Mage restyled as Obsidian Warden (improvement pass 2026-12-10)
- **Source pack:** KayKit Character Pack: Adventurers 1.0 (same pack/license as hero)
- **Source URL:** https://github.com/arabold/rogue-gauntlet `assets/kaykit-adventurers/Mage.glb` @ 65b86af (vendored CC0 copy)
- **Restyle (in battle.gd `_style_character`):** dark blue-black obsidian multiply over the texture, Spellbook/Wand variants hidden, 2H staff kept with added emissive cyan orb + point light, emissive chest core, rotating rune ring at feet; scaled to 2.3–2.45 m (boss presence vs 2.0 m hero). Replaces spider.glb in the Warden slot; spider file retained in repo but unused.

### Character restyles (improvement pass 2026-12-10, all in battle.gd)
- **Cave Goblin:** Orc model restyled — saturated green skin palette, added long ear cones (head bone) and a dagger (hand bone), height 1.38 m (smaller than hero). No CC0 true-goblin GLB was directly fetchable (Quaternius Goblin remains Drive-gated); restyle is the documented fallback.
- **Moss Slime:** glossy clearcoat material, translucent body with emissive inner core, squash-stretch idle.
- **Ember Wolf:** dark charcoal fur, emissive ember eyes + mane spikes + drifting ember particles, tail/ear micro-motion.
- **Hero Knight:** deep-red emissive-trim cape, red helmet plume, glowing visor slit, sword scaled ×1.25.
- **Cohesion:** all characters share roughness 0.82 / specular 0.35 material language, 3/4 facing (±66°), feet planted via AABB ground alignment, blob contact shadows.

### spider.glb — Spider (bonus 4th enemy)
- **Source pack:** Quaternius Animated Monsters (SpiderArmature series)
- **Author:** Quaternius — quaternius.com
- **License:** CC0 1.0
- **Source URL:** https://quaternius.com (file retrieved as the CC0 GLB export
  vendored in https://github.com/arabold/rogue-gauntlet,
  `assets/quaternius-monsters/spider.glb`, commit `65b86afcb60d492d84eb954fbfd2c1c0b161e0d8`)
- **Size / triangles:** 449,008 bytes / 2,712 tris, 1 skin
- **Animations (5):** SpiderArmature|Spider_Idle, SpiderArmature|Spider_Walk,
  SpiderArmature|Spider_Attack, SpiderArmature|Spider_Jump,
  SpiderArmature|Spider_Death
- **Battle mapping:** idle=`SpiderArmature|Spider_Idle`,
  attack=`SpiderArmature|Spider_Attack`, death=`SpiderArmature|Spider_Death`
  (no dedicated hit clip — reuse Idle with a flash/shake, or `Spider_Jump`.)

## Glade props (`assets/props/`)

- **Source pack:** Kenney Nature Kit 2.1
- **Author:** Kenney — kenney.nl
- **License:** CC0 1.0 (all Kenney packs; see https://kenney.nl/support)
- **Source URL:** https://kenney.nl/assets/nature-kit (official archive:
  https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip
  — direct fetch returned 403 from this host, so identical unmodified GLBs
  were taken from the GitHub mirror https://github.com/shorepine/kenney,
  `3d/nature/<file>`; files are the pack's `Models/GLTF format/` exports,
  renamed only by directory)
- **Animations:** none (static props, as expected)

| File | Tris | Bytes | Use |
|---|---|---|---|
| tree_oak.glb | 196 | 14,644 | tree variant 1 |
| tree_oak_dark.glb | 196 | 14,648 | tree variant 2 (ashen) |
| tree_pineRoundC.glb | 206 | 15,332 | tree variant 3 (pine) |
| tree_default_dark.glb | 114 | 9,436 | tree variant 4 (ashen) |
| tree_tall_dark.glb | 72 | 7,008 | tree variant 5 (tall, ashen) |
| stone_largeA.glb | 80 | 7,124 | large stone |
| rock_largeB.glb | 85 | 8,560 | large rock |
| rock_smallA.glb | 16 | 3,044 | small rock |
| grass.glb | 132 | 11,496 | grass tuft |
| grass_large.glb | 224 | 18,504 | large grass tuft |
| plant_bush.glb | 32 | 4,396 | bush |
| plant_bushSmall.glb | 16 | 3,212 | small bush |
| ground_grass.glb | 2 | 1,576 | ground tile (tileable quad) |
| ground_pathStraight.glb | 62 | 5,620 | path tile |
| mushroom_redGroup.glb | 144 | 14,960 | mushroom cluster |
| stump_old.glb | 120 | 9,564 | old stump |
| log.glb | 200 | 14,288 | fallen log |
| flower_purpleA.glb | 76 | 7,112 | flower accent |

Kenney authors trees at ~1 m unit scale; scale up in-scene (e.g. ×6–9 for
trees) or normalize on import.

## Gaps / substitutions

- **Goblin:** substituted with Quaternius Orc (see goblin.glb note). The real
  Quaternius Goblin is CC0 but only reachable via the gated Drive download;
  swap-in is a one-file replacement if fetched later.
- **Ground disc:** no single disc mesh in the Nature Kit; `ground_grass.glb`
  is a tileable ground quad — tile it, or use a Godot `PlaneMesh`/
  `CylinderMesh` disc under the props.
- **Slime/Orc/Spider provenance:** taken from an open-source repo's vendored
  copies of Quaternius's CC0 GLB exports (original pack downloads route
  through Google Drive). License is CC0 at the source (quaternius.com);
  files verified as valid glTF 2.0 binaries with embedded animations.
- **QAL packs:** none used; all Quaternius packs above are the CC0 ones.

## v3 additions (2026-12-10, improvement round 2)

### Audio (`assets/audio/`, 36 files, 1.71 MB)
- **All original procedural synthesis** (Python stdlib oscillators/FM/filtered
  noise, ffmpeg libvorbis encode), author-released **CC0 1.0** — no
  third-party samples, no attribution obligations. Kenney audio packs were
  attempted first; scripted downloads returned 403/JS-challenge from this
  host, so the set was synthesized per brief. Full per-file manifest:
  `assets/audio/AUDIO_MANIFEST.md`.
- **Format:** 44.1 kHz OGG Vorbis; SFX mono ~96 kbps, music/ambience stereo
  ~128 kbps; peaks −3 dB (SFX) / −4 dB (music) / −6 dB (ambience).
- **Loops** (music_title, music_battle, music_cavern, ambient_forest,
  ambient_cavern): tail-to-head crossfade wraps, boundary discontinuity
  measured and passing on both channels; `loop=true` set in `.ogg.import`
  and re-asserted at runtime in battle.gd.
- **Coverage:** per-action SFX (swing/hit/crit/quick/fireburst
  charge+launch+explosion/evade/defend/potion/heal/hero_hurt/levelup/coin),
  per-enemy attack + death sounds (slime/goblin/wolf/warden/imp/golem),
  UI (click/confirm/back/victory/defeat), 3 music loops + 2 ambience loops.
- **Demo mix:** `~/workspace/ember-quest/godot3d-v3-audio-demo.ogg` (20 s,
  rendered from the game stems: title → battle sequence → victory).

### Ember Cavern stage (Whispering Caves) + Night Glade variant
- Built procedurally in battle.gd from existing Kenney rock/stone props
  (darkened) + Godot primitive meshes (lava pools/cracks, crystal shards,
  stalactites/stalagmites) + particle embers. No new model downloads.
- Night Glade is a palette/lighting swap of the Glade set (moonbeam,
  blue ambient, extra fireflies).

### Character v3 changes (battle.gd)
- Fresnel rim-light `next_pass` shader on all character materials
  (per-character rim color), unified with the v2 material language.
- Hero: larger swaying plume, separate flared cape cloth on the chest bone
  (skinned cape can't be re-posed), glowing shield emblem, sword ×1.3.
- Slime: added glossy eye spheres with glints for face readability.
- Warden: brighter rune ring (emission 2.8), pulsing staff orb + chest core.
- Goblin restyle v3: longer ears (0.46 m), hunched 7° lean.
- New cavern enemies: Ember Imp + Stone Golem (logic families added with
  Kotlin scaling formulas; caves rotate imp/goblin/golem/warden).

### New enemy models (v3 hunt, all CC0 — full notes in assets/MODEL_NOTES_V3.md)
- **goblin_true.glb** — Quaternius Goblin via Poly Pizza mirror (CC0),
  215,420 B. Replaces the orc restyle in the Cave Goblin slot; dagger added
  on the Arm.R_end bone in battle.gd. (Blockier EnemyArmature style; the
  smooth-style goblin is QAL-licensed, excluded.)
- **imp.glb** — Quaternius Demon (Ultimate Monsters) via Poly Pizza (CC0),
  485,516 B. Ember Imp; trident kept as its weapon.
- **golem.glb** — "Stan - The Golem" by Shyr (CC0, itch.io), FBX→GLB via
  FBX2glTF with texture downscale + armature normalization (documented in
  MODEL_NOTES_V3.md), 577,764 B. Stone Golem; Earthquake/RockDrops attacks.
- **skeleton.glb** — KayKit Skeletons Warrior (CC0), 4.86 MB. Found but not
  cast in v3 (caves roster is imp/goblin/golem/warden); moved out of the
  project to `../godot3d-unused/` so it doesn't bloat the APK. Available
  for a future area. (Promoted into the project in v4 as `sentinel.glb` —
  see v4 additions below.)

## v4 additions (2026-12-10, full roster / bosses / new areas — Worker A)

Full per-model notes, hunt log, and restyle table: `assets/MODEL_NOTES_V4.md`.
New model bytes: **5,132,516** (budget < 6 MB). The family→model map with
restyle notes and target heights is `FAMILY_MODELS` / `BOSS_MODELS` in
`game_logic.gd`.

### New enemy/boss models (v4 hunt, all CC0)
- **drake_whelp.glb** — Quaternius Dragon (Animated Monsters) via Poly Pizza
  mirror (CC0), 268,896 B. Cast as the Ember Peak **Drake Whelp** (1.6 m)
  and, at 2.2× with a storm restyle, as the **Storm Drake** boss.
  Animations: `DragonArmature|Dragon_Attack/Attack2/Hit/Death/Flying`.
- **sentinel.glb** — KayKit Skeletons Warrior (CC0), 4,863,620 B. The v3
  banked skeleton, promoted byte-identical from `../godot3d-unused/`.
  Cast as the **Citadel Sentinel** (obsidian restyle, 2.3 m). No weapon
  mesh embedded (pack ships weapons as separate files; unarmed clips
  work as-is). Most of its size is the 95-clip KayKit animation set.

### Restyle cast (existing CC0 models, palette/material pass in battle.gd)
- **Frost Hollow:** Frost Slime = slime.glb ice; Frost Wolf = wolf.glb ice;
  Ice Golem = golem.glb ice; Frost Acolyte = warden_mage.glb ice (2.1 m).
- **Ember Peak:** Ash Hound = wolf.glb ash; Magma Imp = imp.glb magma.
- **Obsidian Citadel:** Void Acolyte = warden_mage.glb void (2.1 m);
  Warden Elite = warden_mage.glb elite (2.6 m).
- **Bosses:** Frost Colossus = golem.glb ice at 1.6× (4.1 m); Storm Drake
  = drake_whelp.glb at 2.2× storm; Guardian = warden_mage.glb obsidian
  at 1.3× (3.2 m).

### New stages (areas_v4.gd, procedural — no new prop downloads)
- **Frost Hollow:** snow ground + ice disc, prism ice-crystal clusters,
  snow-capped Kenney pines, additive aurora bands, snowfall particles.
- **Ember Peak:** basalt ground, lava pools + ember vents (flicker lights
  returned for the coordinator), ashfall, volcano backdrop.
- **Obsidian Citadel:** obsidian pillars with emissive rune strips, rune
  ring floor, floating shards (bob via `base_y`/`phase` meta), purple rim.
- Built from existing Kenney props + Godot primitives, mirroring
  battle.gd's glade/cavern stage style. Each builder returns the stage
  root plus environment colors and animation node lists (API documented
  at the top of areas_v4.gd).

## v4 additions (2026-12-10, Worker C: visual polish / accessibility / icon / performance)

### Icon + boot splash (original renders of CC0 assets)
- **icon.png** (512x512, project root) — KayKit knight (hero.glb, CC0) in a
  sword-raised chop wind-up pose on a dark ember-gradient backdrop with
  drifting ember particles; rendered headless by `icon_capture.gd`
  (xvfb + opengl3, same pattern as capture.gd). Verified readable at 64px.
  `project.godot`: `config/icon="res://icon.png"` (icon.svg kept in repo).
- **splash.png** (1080x2400, project root) — "EMBER QUEST / ASHEN GLADE"
  title over the full-body knight on the same ember backdrop.
  `project.godot`: `application/boot_splash/image="res://splash.png"`,
  `boot_splash/bg_color=Color(0.03, 0.012, 0.008, 1)`.
- Regenerate: `xvfb-run godot --path . --rendering-driver opengl3
  --resolution 512x512 -s icon_capture.gd -- icon` (or `--resolution
  1080x2400 ... -- splash`).

### Accessibility + hero tiers + battle FX (new scripts, no new assets)
- **accessibility.gd** (`class_name Accessibility`, RefCounted) — settings
  {high_contrast, text_size normal/large, reduce_flash} persisted to
  `user://emberquest_accessibility.json` (same FileAccess+JSON convention as
  the v3 settings file, kept separate). `apply_to_theme(Theme)` (HC panels,
  3px borders, white text; large text x1.25), `apply_to_control_tree(Control)`
  (scales battle.gd's per-control font overrides from stashed bases, HC
  stylebox pass, restores originals when toggled off), fresnel
  `make_outline_material()` + `apply_outlines(root, enabled)` (appended at
  the end of each material's next_pass chain, after the v3 rim pass), and
  reduce-flash flags `flash_enabled()` / `shake_scale()` (0.25) /
  `flash_alpha_scale()`.
- **hero_tiers.gd** (`class_name HeroTiers`) — `apply_tier(hero_root, level)`
  returns a logging Dictionary. Sword: Lv3 faint emissive, Lv5 blue glow +
  OmniLight3D, Lv8 gold, Lv10+ gold + ember-flame GPUParticles3D on the
  blade. Cape: Lv1 deep red (v3), Lv5 royal blue, Lv10 black + gold emission
  + gold trim strips on the cape-cloth panel. Relies on battle.gd v3 node
  names `1H_Sword` and `Knight_Cape`, plus the unnamed BoxMesh
  (0.52x0.95x0.03) cape cloth under the chest BoneAttachment3D; every
  lookup is defensive (missing node = silent skip, reported in the
  Dictionary). Idempotent across re-applies.
- **battle_fx.gd** (`class_name BattleFx`) — `count_up_label(label, from, to,
  duration, prefix, suffix)` rewards tally tween and
  `fade_transition(control, fade_in, duration, instant)` screen fades; both
  return their Tween and kill any previous helper tween on the same control.

### Texture audit + golem recompression
- Audit result: **no texture in the project exceeds 1024px.** The golem
  files named `*-2048x2048` were already downscaled in v3 (base-color JPGs
  are 512x512, roughness PNGs 256x256; embedded copies inside golem.glb
  match). Largest textures: hero/warden/skeleton atlases at 1024x1024.
  Nothing needed a resize to hit the 1K target.
- Recompression pass (ffmpeg, same filenames/dimensions, keep-if-smaller):
  5 base-color JPGs re-encoded at q:v 3, 2 of 5 roughness PNGs shrank under
  max compression. **Golem texture total 388,169 -> 318,054 bytes
  (70,115 bytes saved, -18%).** Note: Godot imports these losslessly
  (compress/mode=0), so the saving is in source/repo size; VRAM cost was
  already at the 512/256 level.
- Size audit (perf_bench): assets/ total 12,986,846 B (GLB 10,806,496 B,
  audio 1,788,887 B, loose textures 369,141 B). **Project-root PNGs total
  5,274,721 B and ship in the APK** under the current
  `export_filter="all_resources"` with no exclude filter — coordinator
  should add an exclude filter (e.g. `godot3d-*.png,*-battle.png`) or move
  screenshots out of the project; that change is outside Worker C's files.

### Performance (perf_bench.gd)
- `perf_bench.gd` runs a scripted ~60 s battle (time-based action cadence):
  phase A 15 s v3-vanilla, phase B 45 s with v4 features on (HC outlines on
  hero+enemy, Lv10 hero tier, count-up label), plus a GameLogic
  microbenchmark and the size audit above. Full output:
  `perf_bench_v4.txt`. The v3 perf evidence (godot3d-v3-perf-final.png) is
  screenshot-only — no numeric v3 baseline exists in the repo — so phase A
  serves as the in-run v3 baseline.
- Measured 2026-12-10, xvfb + opengl3 **software GL (llvmpipe) on a 1.5-CPU
  shared VM** — absolute frame times do not predict phone performance; use
  the A/B delta and draw-call counts:
  - 360x800 run: A avg 307.3 ms / p95 383.0 / worst 397.2, draw calls 299
    avg (313 max), primitives 122k avg. B avg 350.4 ms / p95 425.0 / worst
    542.3, draw calls 343 avg (363 max), primitives 173k avg. Texture
    memory max 31.8 MB. Logic: 0.042 ms/round, 0.09 ms/battle (300
    battles, 610 rounds) — logic cost is negligible vs rendering.
  - 540x1200 run: A avg 518.7 ms, draws 279; B avg 620.3 ms, draws 313.
  - v4 feature cost: roughly +14-20% frame time under software GL, +34-44
    draw calls (outline pass re-draws 24 character surfaces; particles and
    trim add the rest). On a phone GPU the added draw calls are minor; the
    outline pass doubles vertex work on character meshes only.
- Self-tests in perf_bench all PASS: accessibility save/load roundtrip,
  theme apply, tier descriptions Lv1-12, count-up/fade tween creation, and
  Lv10 tier application on the live hero (sword/cape/cloth all found, light
  + particles + trim added).

## v4 coordinator integration notes (2026-12-10)

- Battle flow wiring (`battle.gd`): map/shop/hero screens, boss challenges
  with intro sweep + enrage presentation + slow-mo death, victory/defeat
  result panel with gold count-up, XP bar + tappable inventory strip,
  level-up allocation panel, area fade transitions, accessibility toggles
  on the title screen (contrast / text size / flash), hero equipment tiers
  applied at spawn and on level-up, Frost/Peak/Citadel stage sets via
  `areas_v4.gd` with shard-bob/aurora-pulse/lava-flicker animation.
- Save schema v4 (`user://emberquest_save.json` via `progression.gd`);
  v3 saves migrate (unlocks derived from victories, `ridge`→`peak`).
- Naming quirk kept for Kotlin parity: frost-area foes read e.g. "Frost
  Frost Wolf" (area prefix + family name), matching the original game.
- Boss rotation: challenge boss kind cycles guardian→drake→sentinel by
  `bosses_defeated % 3`; first-clear rewards key on the area, not the kind.
- Elixir use from the inventory strip does not consume a turn (documented
  deviation; potion use goes through the normal action path).
- Exports: preset.0 "Android" debug vc4 (`com.emberquest.godot3d.debug`),
  preset.1 "Android Release" AAB vc4/1.0.0 (`com.emberquest.game`) with
  keystore placeholders injected at build time only. Android build
  template installed under `android/build/` (`.build_version` 4.7.stable).
- Release AAB (2026-12-10) was assembled manually (aapt2 convert →
  protobuf manifest patch → bundletool) because this sandbox blocks
  Java↔Java TCP, which Gradle's daemon requires; the gradle path in
  `play/release_preset_draft.cfg` remains the build of record for CI.
  The manual AAB uses release native libs, debuggable=false, zero
  permissions, and passed bundletool validate + 16 KB checks.

## v5 (2026-12-10): story/quests, modes, customization, music, polish

- New modules (all original code/text, kid-safe):
  - `story_v5.gd` — intro panels (4), per-area quest chains (3/area × 5:
    hunt → collect shards → boss, chain-gated), quest log lines, merchant
    dialogue (6/area + 6 generic), boss taunts (3/boss kind), victory/defeat
    flavor lines (8 each), ending panels + credits with CC0 attributions
    (KayKit, Quaternius, Kenney). State nests under save key `"story"`.
  - `modes_v5.gd` — Endless waves (scaling, mini-boss every 5, boss every
    10, score = waves survived, between-wave heal/potion), Daily Challenge
    (FNV-1a date seed, 5 foes, 7 modifiers, deterministic), Boss Rush
    (3 bosses back-to-back, 50% heal between, timer), local bests under
    save key `"modes_bests"`.
  - `customization_v5.gd` — hero name entry (default "Ash", ≤12 chars),
    6 cape + 6 plume colors, sword-trail color by tier; persisted in the
    hero dict (`customization`), applied on title + battle hero.
  - `music_v5.gd` — per-area battle tracks with crossfades (Glade/Cavern
    originals; Frost/Peak/Citadel new ffmpeg derivatives of the CC0 stems),
    boss loop (`music_boss`), map theme (`music_map`). Audio dir total
    2.92 MiB (41 files; see `assets/audio/AUDIO_MANIFEST.md`).
  - `polish_v5.gd` — area-name battle banner, low-HP heartbeat + vignette
    pulse (reduce-flash aware), combo counter with milestones, crit gold
    pop, pause menu, consolidated settings panel, Android back handling.
- Save schema v5: `progression.gd` SAVE_VERSION=5 adds top-level `"story"`
  and `"modes_bests"` blocks; v4 saves migrate with defaults.
- GameLogic mode hooks: `mode_crit_mult`, `mode_block_potion/defend`,
  `mode_quick_cd_override`, `mode_heal()`, `push_log()`,
  `clear_mode_modifiers()` (daily modifiers enforce through these).
- Tests: 2,117 assertions green (969 v4 baseline + 1,148 v5:
  story 372, modes 292, custom 180, music 75, polish 194, save 35).
- Exports: both presets now versionCode 5. Debug APK
  `EmberQuest-Godot3D-prototype-v5.apk` (44,106,076 bytes, sha256
  16a198726ed7aa3d2484773d28aa186ad5dfb3215bcd7e07154e983028a3cc53;
  badging vc5/min24/target36; zipalign -P 16 verification successful).
- Release AAB: gradle path staged for GitHub Actions
  (`play/ci/godot-android-release.yml`); local gradle still blocked by the
  sandbox Java TCP daemon issue (see
  `play/ci/gradle-local-attempt-2026-12-10.log`). CI run is the build of
  record once the workflow + secrets are added (see
  `../play-readiness-v5.md`).

## v6 UX overhaul (2026-12-10)

Adam: "The buttons are still a bit to small" + "Full UX overhaul."
Design space 1080x2400; all sizes below are design px.

### Button measurements (before -> after)

| Control | Before | After |
|---|---|---|
| Battle action buttons (6) | 178 h, font 46 | **232 h, font 58**, 20px gaps, damage sub-label ("Attack\n12 dmg") |
| Top-bar Area/Speed/Sound | 64 h, font 28 | **120 h, font 36** (+ new Auto toggle 120 h) |
| Inventory strip Potion/Elixir | 300x150, fonts 56/40/38 | **320x168**, fonts 64/48/44 |
| Title nav (Map/Shop/Hero) | 84 h, font 30 | **132 h, font 38** (+ NEW badges) |
| Title nav2 (Quests/Modes/Custom/Settings) | 80 h, font 28 | **132 h, font 38** (+ NEW badges) |
| START BATTLE | 110 h, font 40 | **160 h, font 54** |
| Title Settings / Reset | 76 / 64 h | **132 / 120 h** |
| Panel buttons (_v5_btn: story/quests/modes/close) | 178 h (via _style_btn) | **232 h, font 58** |
| Result panel buttons | 178 h stacked x5 | **232 h**, primary full-width + 2-col grid |
| Shop Buy/Sell/Close | 280x178, font 44/46 | **320x216**, font 52/54 |
| Map nodes / Close / Enter | 178 h | **216 h**, fonts +6 |
| Map level-up Later | 110 h | **160 h** |
| Hero Close | 178 h | **216 h** |
| Customization swatches | 96x96 | **118 wide x 144 tall** |
| Name field | 96 h | **140 h**, font 46 |
| Settings toggles | 120 h, font 40 | **144 h, font 44** |
| Settings speed buttons | 170x120 | **210x144**, font 48 |
| Settings sliders | 88 h | **120 h** |
| Pause menu buttons | 150 h, font 48 | **190 h, font 54** |
| HP bars | 46 h | **56 h** + 25% segment ticks |
| Body text floor | 22-28px present | **>=32px everywhere** (log 36, XP 32, quest lines 34) |

Every button: font outline 6 (black 0.85), pressed = darkened (distinct
from hover), gold focus border, press scale feedback (0.94 -> back).
Large-text accessibility now also grows touch targets (base min-height
stashed in metadata, scaled x1.25; battle buttons 232 -> 290).

### New systems

- `ux_v6.gd` (new) — size/palette constants (battle colors darkened for
  white-text contrast >= 3:1 WCAG AA large, verified by test), pure
  helpers: `damage_preview` (mirrors GameLogic strike math incl. crit,
  chill/shock, weapon bonuses), `enemy_intent` (boss nova telegraph every
  3rd enemy turn, enrage/wounded/burn states, expected damage),
  `status_chips`, `auto_action`, `normalize_ux_settings`,
  `audit_touch_targets`, and `Tutorial` FSM (Attack -> Fireburst ->
  Potion-or-Defend).
- Guided tutorial battle: prompt bar + pulsing gold highlight on the
  target button, Skip always visible, progress "Tutorial n/3"; runs on
  the first battle until done/skipped; Settings -> Replay Tutorial.
  Persisted in `emberquest_settings.json` (`tutorial_done`).
- First-time UX: one-time TIP panel per screen (map/shop/hero/quests/
  modes/customize), NEW badges on title nav until first visit
  (`visited` + `tooltips_seen` persisted).
- Information design: intent line under enemy HP ("! Charging FROSTFALL
  — Defend or Evade!", "Will strike for about 5"), status chips
  (BURN x3 / CHILL x1 / SHOCK x1 / ENRAGED / NOVA NEXT), button damage
  sub-labels, hold-or-hover preview line ("Fireburst: 21 damage (crit
  31, 12% chance)"), HP segment ticks at 25/50/75%, breadcrumb chip
  (area · gold · gems · level) on every panel and full-screen screen.
- Navigation: every _v5 panel has a dim layer (tap-outside closes) + a
  big top-right Close/Skip button; settings/pause dims tap-close/resume;
  back routing covers quests/modes/customize/level-up/tutorial; title
  back opens a big Yes/No quit confirm when Confirm Before Quit is on
  (never instant-exits). Panel entrances: 180ms fade + scale pop
  (fade-only under reduce-flash).
- Feedback: quest-complete + area-unlock toasts, level-up banner +
  confetti + toast, auto-battle (top-bar Auto toggle + Settings;
  Potion <35% HP -> Fireburst -> Attack, paused during tutorial).
- Layout: one-hand mode (Off/Left/Right — grid anchors to a thumb zone,
  camera h_offset recenters the scene), orientation lock
  (Portrait/Landscape/Auto via DisplayServer), landscape responsive
  layout (3-column grid, 176px buttons, tighter camera; portrait
  restores). Camera pulled back (z 9.6, look y 0.15) so fighters stay
  fully above the taller button block. Safe margins 28/24/36.
- Settings reorganized: Sound / Display (Text Size, One-Hand,
  Orientation) / Gameplay (Battle Speed = animation speed, Auto-Battle,
  Confirm Before Quit, Replay Tutorial) / Accessibility (High Contrast,
  Reduce Flash). New keys persist in the battle settings file;
  `split_settings_state` battle dict extended (test updated).
- Empty states: shop low-gold hint ("Not enough gold yet — win battles
  to earn more gold!"), quest log first-run line, modes locked buttons
  already state their unlock condition (now at 232px/58px).

### Tests

2,202 assertions green: v5 baseline 2,117 (polish suite updated for the
extended settings split) + 85 new `test_v6_ux.gd` (contrast ratios,
preview/intent math, tutorial FSM + live flow, scene-tree button-size
audit >=120px with zero violations, one-hand camera/grid, settings
controls present, large-text button growth, back routing).

## v7 (2026-12-10) — Chapter 2 + crafting + companion + achievements

Adam: "One more improvement round" + "All of it". versionCode 7.

### Chapter 2 — "The Shattered Crown"

Unlocks when the Obsidian Citadel boss falls (boss-gate chain extended:
citadel -> harbor -> library -> summit). Save schema v6 (v5 saves migrate
with empty v7 blocks; modules normalize to defaults).

- **Sunken Harbor** (teal drowned docks, mist + rain-ish spray, water ring,
  sunken bell tower): Tide Crab (spider mesh, teal barnacle shell), Harbor
  Wraith (warden_mage, deep-teal robe + sea-glass orb), Pearl Golem (golem,
  pale nacre + pearl core). Boss: Tide Leviathan (drake_whelp scaled 3.8m,
  TIDEBREAK).
- **Ashen Library** (amber candlelit stacks, floating books, dust motes):
  Page Wraith (warden_mage, parchment/sepia + amber orb), Ink Imp (imp,
  near-black + violet ink glow), Tome Sentinel (sentinel, leather + gold
  trim). Boss: Starfall Warden (warden_mage scaled 3.6m, STARFALL) — boss
  kinds rotate tide/star by bosses-defeated parity in Chapter 2.
- **Starfall Summit** (blue night peak, aurora bands, falling star shards):
  Comet Sprite (imp, icy blue-white), Star Wolf (wolf, deep blue + star
  speckles), Meteor Golem (golem, dark rock + glowing cracks).
- All 9 families reuse existing CC0 Quaternius meshes with palette/material
  restyles in `battle.gd` `_style_character` (documented in
  `game_logic.gd` FAMILY_MODELS). No new model files.
- 9 quests (hunt/shards/boss per area; harbor boss quest introduces the
  Ember Fox), 3 intro panels + 3 ending panels + updated credits, map
  chapter divider labels ("CHAPTER 1 — THE EMBER HEART" / "CHAPTER 2 —
  THE SHATTERED CROWN"), 3 new charms (Tidepearl, Sageleaf, Starfall Crown).
- Music: `music_harbor.ogg` (battle theme -2 semitones + echo),
  `music_library.ogg` (title theme -4 st), `music_summit.ogg` (battle
  theme +4 st) — ffmpeg pitch derivatives of the existing CC0 stems, same
  license as the source tracks.

### Crafting + equipment (`crafting_v7.gd`)

Materials drop from victories: Ember Shards (existing hero["shards"]),
Frost Crystals (Frost Hollow), Harbor Pearls (Harbor), Star Iron (Summit);
bosses add a 30% secondary (Citadel -> Star Iron, Summit -> Ember Shard).
Forge screen (title nav + result panel): sword +1..+5 (+4 ATK/tier,
30/60/110/180/280g + materials), armor tiers 1..4 (+2 DEF/tier,
50/100/170/260g; cape tinted per tier via `armor_tint`), Greater Potion
(heal 90, free action button under the inventory strip), Revive Feather
(first lethal blow revives at ceil(50% max HP)). Forge feedback: spark
burst + floating text in the recipe's spark color + coin/slam sfx.

### Ember Fox companion (`companion_v7.gd`)

Unlocks on the Sunken Harbor boss quest. Quaternius CC0 wolf mesh retinted
ember-orange (0.85, 0.42, 0.12) at 0.62m, spawned beside the hero with an
idle hop. Passive choice at unlock, changeable in the Companion panel:
Ember Fang (+5% crit) or Warm Embers (heals 3 HP after each enemy strike,
never resurrects — only the Revive Feather does). Name editable (12 chars).

### Achievements (`achievements_v7.gd`)

20 achievements (first victory/boss, 100 victories, flawless boss, endless
wave 20, daily 7-day streak, forge +5, armor tier 4, Chapter 2 clear,
revive, crit/potion counters, ...). Achievements screen with progress
bars; gold toast on unlock; counters stored in the save.

### Bug sweep (v7 fixes, all regression-tested)

- Double-name enemies fixed: area prefix skipped when the family name
  already starts with it ("Frost Acolyte", not "Frost Frost Acolyte";
  "Obsidian Warden", "Ember Wolf"). Old quirk-expecting tests updated.
- Hero HP line: two-line wrap-safe format (name/Lv/HP, then
  Potions/Elixirs/Greater/Feathers) + autowrap; enemy name autowrap.
- Top-bar gold/gems label right-aligned with clip off (no more Gems
  clipping at narrow widths).
- Daily modifiers now disable blocked buttons outright with a "Blocked"
  sub-label (Potion/Defend), and re-enable cleanly outside the modifier.
- Dual-width layout audit (720x1600 + 1080x2400, `test_v7_integration.gd`):
  found and fixed the bottom action row overflowing the viewport by 78px
  (v7 strip row + two-line HP text) — reclaimed via log height, root
  separation, grid v-separation and bottom margin. Panels clamp to
  viewport-40px on both axes. Screenshot review additionally caught
  crafting/companion panel content overflowing the panel's right edge
  (long button text) — fixed with two-line labels, autowrap and smaller
  button fonts, now guarded by panel-children-inside-panel assertions.
  All screens verified inside the viewport at both widths.

### Save export/import (`save_transfer_v7.gd`)

Settings -> Export Save writes `user://emberquest_save_export.json` and
copies the JSON to the clipboard; Import reads clipboard (file fallback),
validates (schema, version <= 6, hero/progression blocks), shows a summary
confirm panel, then replaces the save and reloads. No cloud, no accounts.

### Gamepad + keyboard

Focus neighbors wired across the action grid (wrapping), gold focus ring on
every styled button, grab-focus on battle enable; ui_accept/ui_cancel work
through Godot's built-in focus system. Keyboard: 1-6 battle actions,
P potion, E elixir, G greater potion.

### Localization (`i18n_v7.gd`)

UI strings externalized to a strings table (en source). Spanish (es) full
UI translation — machine translation, pending human review (marked in
code). Language picker in Settings; story text stays English with an
in-game note. Battle buttons, top bar, panels and save-transfer strings
are localized; area/quest/story text remains EN.

### Tests

6,311 assertions green: v6 baseline 2,202 (expectations updated where v7
intentionally supersedes: 8 areas, save v6, 24 quests, 11 music tracks,
clean enemy names) + 3,760 module tests (chapter2 805, crafting 1,709,
companion/achievements 569, i18n/save 677) + 207 integration tests
(gating, naming sweep, revive/companion logic, save v6 roundtrip + v5
migration, daily-disable, dual-width layout audit at 720x1600 AND
1080x2400, panels, settings controls).

### Perf A/B (software GL, `perf_bench_v7.gd`)

Glade battle (v6 content): 462.05 ms avg, 270 draw calls, 114,858
primitives. Sunken Harbor + Ember Fox (v7 content): 473.83 ms avg, 291
draw calls, 133,607 primitives. Frame-time delta **+2.55%** (target
<= +5%). Texture memory max 54.5 MB. Assets: 20.3 MB total (GLB 15.9 MB,
audio 3.9 MB incl. 3 new music tracks, textures 0.39 MB). Load-to-battle
14.6 s on the shared VM (software GL; not phone-representative).
