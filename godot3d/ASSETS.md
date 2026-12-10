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
  for a future area.
