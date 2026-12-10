# Ember Quest Godot 3D — Model Notes v3 (new enemy cast)

Gathered 2026-12-10. All four models are **CC0 1.0** (public domain), fetched as
direct file downloads (no accounts/logins). Each file verified as binary glTF
(magic `glTF`, version 2), < 8 MB, self-contained (no external texture URIs).
Heights are bind-pose skinned AABBs computed from the GLB (joint world
matrices × inverse bind matrices); bind poses raise/spread arms, so standing
in-animation height is lower — `battle.gd`'s AABB normalization applies as
with the existing cast. No `.gd` files were modified; no existing assets
overwritten.

## goblin_true.glb — REAL Goblin (Quaternius)

- **Source:** Quaternius "Goblin" (Animated Monsters / EnemyArmature series),
  via the creator's Poly Pizza mirror: https://poly.pizza/m/OdCOFSmEhl
  (file: https://static.poly.pizza/54e0fd61-6898-4b17-b039-8fa656d02954.glb).
  Pack home: https://quaternius.com
- **License:** CC0 1.0 (Poly Pizza page: "Public Domain (CC0)", author
  Quaternius). The older Drive-gated download is bypassed by this mirror —
  the same channel the existing `wolf.glb` came through.
- **Size:** 215,420 bytes · 2,912 tris · 1 skin · 1 embedded PNG atlas
- **Animations (7):** `EnemyArmature|EnemyArmature|EnemyArmature|Attack`,
  `...|Death`, `...|HitRecieve`, `...|Idle`, `...|Jump`, `...|Run`,
  `...|Walk` (triple prefix is in the file; reference verbatim)
- **Materials:** `Atlas` (single textured atlas)
- **Meshes/nodes:** mesh `Goblin`; bones `Root`, `Leg.L/R`, `Body`, `Head`,
  `Head_end`, `Arm.L/R`, `Arm.L_end/R_end` (hand bones — attach a dagger to
  `Arm.R_end` if wanted; no weapon mesh ships in the file)
- **Height:** bind-pose AABB 2.95 m tall × 2.13 m wide × 1.19 m deep
  (Y 0.01–2.96); normalize to ~1.3–1.4 m in scene like the current goblin slot
- **Look:** small green humanoid with ear fins and a pink nose, chibi
  proportions. Blockier/rounded-cube construction than the smooth
  CharacterArmature orc — this is Quaternius's older EnemyArmature style
  (same series as the blocky demon/zombie). It is the only CC0-fetchable
  true goblin found; the smooth-style Quaternius goblin lives in the newer
  Bestiary pack under the Quaternius Asset License (QAL, not CC0), so it was
  excluded.
- **Battle mapping:** idle=`...|Idle`, attack=`...|Attack`,
  hit=`...|HitRecieve`, death=`...|Death`, move=`...|Run`

## skeleton.glb — Skeleton Warrior (KayKit Skeletons 1.0)

- **Source:** KayKit Character Pack: Skeletons 1.0, official GitHub repo
  https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0
  (file `addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Warrior.glb`,
  commit `15b62b9bad122f72926c10fb14d622c73819fa54`; pack page:
  https://kaylousberg.itch.io/kaykit-skeletons)
- **License:** CC0 1.0 (repo `LICENSE.txt`; same license text as
  `assets/LICENSE-KayKit-CC0.txt`)
- **Size:** 4,863,620 bytes · 5,934 tris · 1 skin · embedded PNG texture
  (self-contained; the pack's separate `skeleton_texture.png` is not needed)
- **Animations (95):** `Idle`, `Idle_B`, `Idle_Combat`, `Walking_A/B/C`,
  `Walking_Backwards`, `Walking_D_Skeletons`, `Running_A/B/C`,
  `Running_Strafe_Left/Right`, `1H_Melee_Attack_Chop`,
  `1H_Melee_Attack_Jump_Chop`, `1H_Melee_Attack_Slice_Diagonal`,
  `1H_Melee_Attack_Slice_Horizontal`, `1H_Melee_Attack_Stab`,
  `2H_Melee_Attack_Chop/Slice/Spin/Spinning/Stab`, `2H_Melee_Idle`,
  `Dualwield_Melee_Attack_Chop/Slice/Stab`, `Unarmed_Melee_Attack_Kick`,
  `Unarmed_Melee_Attack_Punch_A/B`, `Unarmed_Idle`, `Unarmed_Pose`, `Block`,
  `Block_Attack`, `Block_Hit`, `Blocking`, `Hit_A`, `Hit_B`, `Death_A`,
  `Death_A_Pose`, `Death_B`, `Death_B_Pose`, `Death_C_Pose`,
  `Death_C_Skeletons`, `Death_C_Skeletons_Resurrect`,
  `Skeletons_Awaken_Floor`, `Skeletons_Awaken_Floor_Long`,
  `Skeletons_Awaken_Standing`, `Skeleton_Inactive_Standing_Pose`,
  `Skeletons_Inactive_Floor_Pose`, `Spawn_Air`, `Spawn_Ground`,
  `Spawn_Ground_Skeletons`, `Dodge_Backward/Forward/Left/Right`,
  `Jump_Start/Idle/Land/Full_Short/Full_Long`, `1H_Ranged_Aiming/Reload/Shoot/Shooting`,
  `2H_Ranged_Aiming/Reload/Shoot/Shooting`, `Spellcast_Long/Raise/Shoot/Summon`,
  `Spellcasting`, `Throw`, `Interact`, `PickUp`, `Use_Item`, `Cheer`,
  `Taunt`, `Taunt_Longer`, `Sit_Chair_Down/Idle/Pose/StandUp`,
  `Sit_Floor_Down/Idle/Pose/StandUp`, `Lie_Down/Idle/Pose/StandUp`, `T-Pose`
  — same clip vocabulary as `hero.glb` (shared KayKit rig family)
- **Materials:** `skeleton`, `Glow` (eye glow)
- **Meshes/nodes:** `Skeleton_Warrior_Head/Jaw/Body/ArmLeft/ArmRight/LegLeft/LegRight/Helmet/Cloak/Eyes`;
  bones `root`, `hips`, `spine`, `chest`, `head`, `upperarm.l/r`,
  `handslot.l`, `handslot.r` (weapon attach slots), plus IK/control bones.
  **No weapon mesh is embedded** — the pack ships weapons as separate
  `.gltf` files (`Skeleton_Axe.gltf`, `Skeleton_Blade.gltf`,
  `Skeleton_Shield_Large_A/B.gltf`, …) in `Assets/gltf/` of the same repo;
  attach one to `handslot.r` (and a shield to `handslot.l`) if the warrior
  should be armed. Unarmed clips (`Unarmed_Melee_Attack_Punch_A`) work as-is.
- **Height:** bind-pose AABB 2.59 m tall × 1.94 m wide × 1.46 m deep
  (Y 0.00–2.59, helmet included) — matches KayKit hero scale (~2.0 m in
  Idle after normalization)
- **Battle mapping:** idle=`Idle` (or `Idle_Combat`), attack=
  `1H_Melee_Attack_Chop` (armed) / `Unarmed_Melee_Attack_Punch_A` (unarmed),
  hit=`Hit_A`/`Hit_B`, death=`Death_C_Skeletons` (bone-collapse, skeleton-
  specific) or `Death_A`, spawn=`Skeletons_Awaken_Standing`

## golem.glb — "Stan" Stone Golem (Shyr)

- **Source:** "Stan - The Golem" by Shyr, https://shyr.itch.io/stan-the-golem
  (free upload "STAN The Golem - IK", `Golem2.fbx`, 29 MB FBX)
- **License:** CC0 (stated on the itch page: "License CC0 — Free for
  personal and commercial use. Modification is allowed")
- **Conversion (documented modification):** FBX → GLB with FBX2glTF 0.13.1
  (`-b --anim-framerate bake30`); raw output was 28 MB (ten 2048×2048 PNGs),
  so textures were resized (base color → 512×512 JPEG q88, metallic-roughness
  → 256×256 PNG; alpha was binary padding-only, materials set OPAQUE) and
  the `Armature` node scale/translation was normalized ×0.25 (FBX armature
  scale 100 made the raw import 11 m tall). No geometry or animation data
  was altered.
- **Size:** 577,764 bytes · 556 tris · 10 skins (5 body meshes + IK skins) ·
  10 embedded images
- **Animations (6):** `Armature|Idle`, `Armature|Walk`, `Armature|RockDrops`
  (attack: rocks from sky), `Armature|Earthquake` (attack: ground slam),
  `Armature|Take Damage`, `Armature|Death` (collapse)
- **Materials:** `M_Arms`, `M_Chest`, `M_Head`, `M_Hips`, `M_Legs`
  (stone-textured PBR)
- **Meshes/nodes:** meshes `Arms`, `Chest`, `Head`, `Hips`, `Legs`; bones
  `Root`, `Center`, `Body`, `Head`, `Head_end`, `UpperArm_L/R`,
  `LowerArm_L/R`, `Hand_L/R`, `Leg_L/R`, `Feet_L/R`, plus IK bones
  (`IK_Hand_*`, `IK_Feet_*`, `IK_Elbow_*`, `IK_Knee_*`) and 32 empty
  `WGT-*` rig-widget nodes (no meshes — harmless, can be hidden/ignored)
- **Height:** bind-pose AABB 2.75 m tall × 0.93 m wide × 2.54 m deep
  (Y −0.01–2.74; depth is the bind pose's forward-stretched arms)
- **Look:** hulking grey stone-block construct, huge block fists, sunken
  head — a true stone golem. More angular/textured than the flat-color
  KayKit/Quaternius cast; the shared roughness/specular restyle in
  `battle.gd` should pull it into the family. Scale up for boss presence.
- **Battle mapping:** idle=`Armature|Idle`, attack=`Armature|Earthquake`
  (or `Armature|RockDrops`), hit=`Armature|Take Damage`,
  death=`Armature|Death`, move=`Armature|Walk`
- **Why not Quaternius's golem:** Quaternius's golem-line model is the
  "Goleling / Goleling Evolved" (Ultimate Monsters) — inspected and rejected:
  it is a green flying head with bat wings (Goleling_Main is green,
  `Flying_Idle`/`Headbutt` clips), not a stone construct. KayKit's golem is
  in the paid Skeletons EXTRA tier (not CC0-fetchable). Other CC0 golems
  found were static (Mint.gg, 19,696 tris, no rig) or custom-licensed
  (Gaitkit/polyfork, no-resale terms ≠ CC0). OpenGameArt golems
  (Rock/Castle/Bone/Earth Elemental) are CC-BY 3.0. Stan was the only
  CC0 + animated + stone golem that fit.

## imp.glb — Demon (Quaternius, Ultimate Monsters)

- **Source:** Quaternius "Demon" (Ultimate Monsters, CharacterArmature
  series), via Poly Pizza mirror: https://poly.pizza/m/LnfIziKv4o
  (file: https://static.poly.pizza/46b52ba4-5d2a-4fc8-85cc-3e980f199141.glb;
  bundle: https://poly.pizza/bundle/Ultimate-Monsters-Bundle-5oyGWAmOB6)
- **License:** CC0 1.0 (bundle + model page: "Public Domain (CC0)")
- **Size:** 485,516 bytes · 6,712 tris · 2 skins · no textures (flat
  material colors, same language as the existing orc/wolf)
- **Animations (14):** `CharacterArmature|Idle`, `...|Walk`, `...|Run`,
  `...|Punch`, `...|Weapon`, `...|HitReact`, `...|Death`, `...|Jump`,
  `...|Jump_Idle`, `...|Jump_Land`, `...|Duck`, `...|Wave`, `...|Yes`,
  `...|No` — identical clip set to the existing `goblin.glb` (orc)
- **Materials:** `Demon_Main` (deep red), `Black`, `Eye_White`, `Eye_Black`
- **Meshes/nodes:** meshes `Demon` and `Trident` (skinned weapon in hand —
  hide the `Trident` node if an unarmed imp is wanted); bones `Root`,
  `Body`, `Hips`, `Torso`, `Neck`, `Head`, `Shoulder.L/R`, `UpperArm.L/R`,
  `LowerArm.L/R`, full finger bones, `UpperLeg.L/R`, `Foot.L/R`
- **Height:** bind-pose AABB 2.94 m tall × 3.60 m wide × 2.04 m deep
  (Y −0.02–2.93; T-pose arm span + trident inflate width) — normalize to
  ~1.2–1.5 m for imp scale
- **Look:** small red chibi demon — horns, pointed ears, fangs, halo,
  trident. Smooth Quaternius style, matches the existing cast directly.
  (Alternatives inspected: the blocky EnemyArmature demon and the winged
  `Demon_Flying`; this ground demon with a weapon reads best as an imp.)
- **Battle mapping:** idle=`CharacterArmature|Idle`,
  attack=`CharacterArmature|Weapon` (trident) or `...|Punch`,
  hit=`CharacterArmature|HitReact`, death=`CharacterArmature|Death`

## Hunt log — what was tried

- **KayKit GitHub org** (`KayKit-Game-Assets`): Skeletons 1.0 repo gave
  `skeleton.glb` directly. Halloween Bits checked — props only, no golem.
  KayKit golem exists only in paid EXTRA tiers.
- **Poly Pizza (Quaternius mirror):** Ultimate Monsters bundle + search gave
  the goblin (CC0), three demons (chose the trident demon for imp), and the
  Goleling pair (rejected for golem — green flying heads, not stone).
  Poly Pizza "Golem"/"Ogre" by joney_lol are CC-BY 3.0 — excluded.
- **Quaternius packs:** RPG Character Pack (Nov 2020, OpenGameArt zip) has
  6 human heroes, no goblin. Ultimate RPG Characters likewise hero-only.
  The smooth goblin is in the QAL-licensed Bestiary — excluded by the
  CC0-only rule. Ultimate Monsters has no ground golem.
- **Kenney:** no animated monster/golem character packs (the "RPG Enemies"
  pack referenced by one third-party doc does not exist — 404).
- **OpenGameArt:** all golems found (Rock, Castle, Bone, Earth Elemental,
  Elemental) are CC-BY 3.0; "lava golem" is CC0 but `.blend`-only PSX style.
- **itch.io:** "Stan - The Golem" (CC0, animated) fetched via itch's free
  download flow and converted FBX→GLB. Other itch golems: paid, 2D
  sprites, no animations, or custom no-redistribution licenses.
- **Static/custom-license rejects:** Mint.gg Stone Golem (CC0 but static,
  AI-generated, 19.7k tris), Gaitkit/polyfork golems (custom licenses,
  walk-only), Grab3D golem (CC0 but ~400k tris / 30 MB).

**Result: all 4 of 4 models found CC0-fetchable and delivered** —
`goblin_true.glb`, `skeleton.glb`, `golem.glb`, `imp.glb` (total
5,942,660 bytes added). No multi-file models; every file is a single
self-contained `.glb`.
