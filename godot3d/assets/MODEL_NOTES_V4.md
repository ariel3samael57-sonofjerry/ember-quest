# Ember Quest Godot 3D — Model Notes v4 (full roster, bosses, new areas)

Gathered 2026-12-10 (Worker A). Two new model files enter the project
(**5,132,516 bytes total, budget < 6 MB**); every other v4 cast member is a
documented restyle of an existing CC0 model already in `assets/`. All files
verified as binary glTF 2.0 (magic `glTF`), self-contained (no external
texture URIs). Heights are bind-pose skinned AABBs (joint world matrices ×
inverse bind matrices, same method as MODEL_NOTES_V3.md); bind poses spread
wings/arms, so standing in-animation height is lower — `battle.gd`'s AABB
normalization applies as with the existing cast. The family→model map with
restyle notes and target heights lives in `game_logic.gd` (`FAMILY_MODELS`,
`BOSS_MODELS`) for the coordinator.

## drake_whelp.glb — Dragon (Quaternius) — NEW DOWNLOAD

- **Source:** Quaternius "Dragon" (Animated Monsters, DragonArmature series),
  via the creator's Poly Pizza mirror: https://poly.pizza/m/VBvzjFIYws
  (file: https://static.poly.pizza/9714f533-5d2d-4cfd-b8f1-c8dfff64a672.glb).
  Pack home: https://quaternius.com
- **License:** CC0 1.0 (Poly Pizza page: "Public Domain (CC0)", author
  Quaternius) — same channel as `wolf.glb` / `goblin_true.glb` / `imp.glb`.
- **Size:** 268,896 bytes · 1,344 tris · 1 skin · no textures (flat material
  colors: `Main`, `Belly`, `Claws`, `Wings`, `Eyes`)
- **Animations (5):** `DragonArmature|Dragon_Attack`,
  `DragonArmature|Dragon_Attack2`, `DragonArmature|Dragon_Hit`,
  `DragonArmature|Dragon_Death`, `DragonArmature|Dragon_Flying`
  (reference verbatim; Godot keeps the `DragonArmature|` prefix)
- **Meshes/nodes:** meshes `Dragon` + `Eyes`; bones `Root`, `BodyRoot`,
  `Body`, `Neck`, `Head`, `Face`, `Nose`, `Shoulder.L/R`, `Wing1–4.L/R`,
  `UpperLeg.L/R`, `LowerLeg.L/R`, `Feet.L/R`
- **Height:** bind-pose AABB 3.54 m tall × 5.28 m wide (wingspan) × 4.15 m
  deep (Y 0.12–3.66) — wings are spread in bind pose; normalize by height
  to ~1.6 m for the whelp and expect a wide silhouette.
- **Look:** quadruped dragon with bat wings, horns, belly plates — the
  older Quaternius monster style (same series as `slime.glb`/`spider.glb`).
- **Battle mapping:** idle=`DragonArmature|Dragon_Flying` (hover) or a
  held first frame of `Dragon_Attack`; attack=`Dragon_Attack`
  (bite/claw) / `Dragon_Attack2` (nova), hit=`Dragon_Hit`,
  death=`Dragon_Death`, move=`Dragon_Flying`
- **Casting:** `ridge_drake_whelp` at target height 1.6 m (native warm
  palette reads as an ember drake); **Storm Drake boss** (`boss_storm`) =
  same model at **2.2× scale** (target height 3.5 m) with a storm
  restyle — desaturate `Main`/`Wings` toward storm grey-blue, cyan emissive
  eyes + lightning-arc accents. One file, two casts (the task's documented
  fallback; no second CC0 dragon with a distinct rig was fetchable — see
  hunt log).

## sentinel.glb — Skeleton Warrior (KayKit Skeletons 1.0) — PROMOTED FROM BANK

- **Source:** KayKit Character Pack: Skeletons 1.0, official GitHub repo
  https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0
  (file `addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Warrior.glb`,
  commit `15b62b9bad122f72926c10fb14d622c73819fa54`; pack page:
  https://kaylousberg.itch.io/kaykit-skeletons)
- **License:** CC0 1.0 (repo `LICENSE.txt`; same text as
  `assets/LICENSE-KayKit-CC0.txt`)
- **Provenance:** downloaded during the v3 hunt (see MODEL_NOTES_V3.md,
  "skeleton.glb"), banked outside the project in `../godot3d-unused/` to
  keep the v3 APK lean, and promoted into `assets/` for v4 as
  `sentinel.glb` — byte-identical copy, no re-download.
- **Size:** 4,863,620 bytes · 5,934 tris · 1 skin · embedded PNG texture
  (Godot extracts `sentinel_skeleton_texture.png` on import)
- **Animations (95):** full KayKit vocabulary — `Idle`, `Idle_Combat`,
  `1H_Melee_Attack_Chop/Slice/Stab`, `Block`/`Blocking`, `Hit_A`/`Hit_B`,
  `Death_A`, `Death_C_Skeletons` (bone-collapse), `Skeletons_Awaken_Standing`,
  `Spellcast_*`, etc. (full list in MODEL_NOTES_V3.md). Verified present by
  test_v4_roster.gd after import.
- **Meshes/nodes:** `Skeleton_Warrior_Head/Jaw/Body/ArmLeft/ArmRight/
  LegLeft/LegRight/Helmet/Cloak/Eyes`; bones incl. `handslot.l/r` weapon
  attach slots. **No weapon mesh embedded** — the pack ships weapons as
  separate `.gltf` files (`Skeleton_Blade.gltf`, `Skeleton_Shield_Large_A.gltf`)
  in the same repo; attach to `handslot.r`/`handslot.l` if the sentinel
  should be armed, or use unarmed clips as-is.
- **Height:** bind-pose AABB 2.59 m tall × 1.94 m wide × 1.46 m deep
  (Y 0.00–2.59) — matches KayKit hero scale.
- **Battle mapping:** idle=`Idle_Combat`, attack=`1H_Melee_Attack_Chop`
  (armed) / `Unarmed_Melee_Attack_Punch_A` (unarmed), hit=`Hit_A`/`Hit_B`,
  death=`Death_C_Skeletons`, spawn=`Skeletons_Awaken_Standing`
- **Casting:** `citadel_sentinel` at 2.3 m with an obsidian restyle (dark
  multiply, purple `Glow` eye material, rune trim). APK note: this file is
  4.86 MB of the 5.13 MB v4 model budget — most of it is the 95-clip
  animation set; if APK size becomes a concern, strip unused clips at
  import time (Godot import "animation" options) rather than dropping the
  model.

## Restyle cast (no new files — existing CC0 models, palette/material pass)

Restyles are applied by the coordinator in `battle.gd`'s `_style_character`
(same mechanism as the v2/v3 goblin/warden/wolf restyles). `FAMILY_MODELS`
in game_logic.gd carries the per-family note + target height.

| Family | Model | Restyle |
|---|---|---|
| frost_slime | slime.glb | ice: pale cyan glossy/translucent body, frost-white core |
| frost_wolf | wolf.glb | ice: white-grey fur, cyan eyes, snow-drift particles |
| ice_golem | golem.glb | ice: pale blue stone tint, cyan chest-core glow |
| frost_acolyte | warden_mage.glb | ice: frost-blue robe tint, cyan orb, snow rune ring, 2.1 m |
| ash_hound | wolf.glb | ash: charcoal-grey fur, dull orange eyes, ash-drift particles |
| magma_imp | imp.glb | magma: dark basalt skin, emissive orange cracks + trident |
| void_acolyte | warden_mage.glb | void: deep purple tint, violet orb, void rune ring, 2.1 m |
| warden_elite | warden_mage.glb | elite: obsidian + gold trim, brighter core, 2.6 m |
| boss_frost (Frost Colossus) | golem.glb | ice golem at 1.6× (4.1 m), cyan core, frost-breath particles |
| boss_storm (Storm Drake) | drake_whelp.glb | drake at 2.2× (3.5 m), storm grey-blue, lightning arcs |
| boss_guardian (Guardian) | warden_mage.glb | obsidian warden-mage at 1.3× (3.2 m), gold-trim elite pass |

## Hunt log — what was tried for a dragon

- **Poly Pizza (Quaternius mirror):** the Dragon above is the Animated
  Monsters dragon (ground quadruped, 5 clips). The Ultimate Monsters
  bundle's dragon (8 clips, flying set) is the same CC0 lineage; the
  Animated Monsters file was chosen because its Attack/Attack2/Hit/Death
  set maps 1:1 onto battle slots and its ground stance suits a whelp.
- **KayKit:** no dragon in the free CC0 packs (Adventurers/Skeletons have
  none; the golem/dragon tier is paid EXTRA).
- **Kenney:** no dragon/monster character pack (Nature Kit props only).
- **OpenGameArt / itch.io:** CC0 dragons found were static, `.blend`-only,
  or custom-licensed — excluded by the CC0 + animated + GLB bar, same as
  the v3 golem hunt.
- **Result:** one dragon file serves both the whelp and the Storm Drake
  boss (2.2× + storm restyle), per the task's documented fallback. Total
  new model bytes: **5,132,516** (drake 268,896 + sentinel 4,863,620),
  plus Godot-generated `.import` sidecars and the extracted 17 KB skeleton
  texture.
