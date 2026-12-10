extends RefCounted
class_name CompanionV7

## Ember Quest v7 — COMPANION (the Ember Fox; pure logic, no scenes/UI).
## A small fox companion befriended by defeating the harbor boss. It grants
## one switchable passive: Ember Spark (+5% critical chance) or Warm Embers
## (heal 3 HP each turn). This file owns only the companion state and its
## math; battle.gd / the coordinator owns scenes, models, and the save file.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## State (JSON-safe; nest it under a "companion" key in the save file):
##   var companion: Dictionary = CompanionV7.default_state()
##   companion = CompanionV7.normalize_state(loaded.get("companion", {}))
##   # state shape: {"unlocked": bool, "name": String (<= 12 chars),
##   #               "passive": "crit" | "heal"}
##
## Unlock hook (after a story quest completes / its reward is claimed):
##   if CompanionV7.should_unlock(story) and not CompanionV7.is_unlocked(companion):
##       var res := CompanionV7.unlock(companion)
##       companion = res["state"]
##       show_toast(res["message"])   # "Ember the Ember Fox joined..."
##       # also feed AchievementsV7: record(ach, {"type": "companion_unlock"})
##   should_unlock() reads story_state["quests"]["harbor_boss"]["completed"]
##   and tolerates any missing keys, so it is safe to call on every victory.
##   unlock() is idempotent: calling it again returns ok with the same state.
##
## Battle hooks:
##   crit chance:  chance = base_chance + CompanionV7.crit_bonus(companion)
##   end of turn:  var heal := CompanionV7.apply_turn_heal(companion, logic.hero)
##                 if heal["healed"] > 0: log(heal["message"])
##   Call apply_turn_heal once per full turn, after the enemy phase resolves.
##   It mutates hero["hp"] in place (capped at max_hp) and heals 0 when the
##   companion is locked, the crit passive is active, or the hero is at full
##   HP or fallen (hp <= 0). heal_per_turn() exposes the raw passive value.
##
## Companion panel (hero screen):
##   for line in CompanionV7.portrait_lines(companion): add_label(line)
##   var res := CompanionV7.set_passive(companion, "heal")  # or "crit"
##   var res := CompanionV7.rename(companion, name_edit.text)
##   if res["ok"]: companion = res["state"]; save_game()
##   set_passive()/rename() require the companion to be unlocked; on failure
##   they return ok=false and the (normalized) input state unchanged.
##   rename() trims and clamps to 12 chars; an empty name is rejected.
##
## 3D model (battle / portrait scene):
##   MODEL["asset"] is the existing wolf.glb, restyled as a fox (see MODEL).
##   Spawn it beside the hero, AABB-normalize to MODEL["target_height"]
##   metres (battle.gd's normalization), and apply the restyle notes: an
##   orange-ember coat tint, cream chest/tail tip, and a warm rim light.
##   MODEL["restyle"] also notes scale 0.55 relative to the wolf enemy slot;
##   target_height is the authoritative size for normalization.
##
## All helpers are pure: they return a NEW state Dictionary and never mutate
## their input state. apply_turn_heal() is the one exception by design — it
## mutates the hero Dictionary's "hp" (the GameLogic hero shape) in place.

## Story quest that befriends the fox (story_state quest id).
const UNLOCK_QUEST := "harbor_boss"

const CRIT_BONUS := 0.05 # Ember Spark: +5% critical chance
const HEAL_PER_TURN := 3 # Warm Embers: heal 3 HP each turn

const DEFAULT_NAME := "Ember"
const NAME_MAX_LENGTH := 12
const DEFAULT_PASSIVE := "crit"

## The two switchable passives. Exactly one is active at a time.
const PASSIVES := {
	"crit": {"name": "Ember Spark", "desc": "+5% critical chance"},
	"heal": {"name": "Warm Embers", "desc": "Heal 3 HP each turn"},
}

## 3D model for the fox. The asset is the existing Quaternius wolf
## (assets/wolf.glb, CC0 1.0 — see assets/MODEL_NOTES_V3.md for the wolf's
## provenance and license); the Ember Fox is a documented retint/restyle of
## that model, not a new asset, so no new license or attribution is needed.
const MODEL := {
	"asset": "res://assets/wolf.glb",
	"restyle": "Ember Fox: orange-ember coat, cream chest/tail tip, smaller scale 0.55, warm rim light",
	"target_height": 0.62,
}


# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

static func default_state() -> Dictionary:
	return {"unlocked": false, "name": DEFAULT_NAME, "passive": DEFAULT_PASSIVE}


## Clean any loaded companion value (JSON floats, missing keys, junk) into
## the canonical shape: name trimmed and clamped to 12 chars (empty or
## non-string names fall back to "Ember"), passive forced to a known id.
static func normalize_state(raw: Variant) -> Dictionary:
	var out := default_state()
	if not (raw is Dictionary):
		return out
	var data: Dictionary = raw
	out["unlocked"] = bool(data.get("unlocked", false))
	out["name"] = _clean_name(data.get("name", DEFAULT_NAME))
	var passive_raw: Variant = data.get("passive", DEFAULT_PASSIVE)
	var passive := String(passive_raw).strip_edges().to_lower() if passive_raw is String else DEFAULT_PASSIVE
	out["passive"] = passive if PASSIVES.has(passive) else DEFAULT_PASSIVE
	return out


static func _clean_name(raw_name: Variant) -> String:
	if not (raw_name is String):
		return DEFAULT_NAME
	var cleaned := String(raw_name).strip_edges()
	if cleaned.length() > NAME_MAX_LENGTH:
		cleaned = cleaned.substr(0, NAME_MAX_LENGTH).strip_edges()
	return cleaned if cleaned != "" else DEFAULT_NAME


static func is_unlocked(state: Dictionary) -> bool:
	return bool(normalize_state(state)["unlocked"])


# ---------------------------------------------------------------------------
# Unlocking
# ---------------------------------------------------------------------------

## True when the story state shows the harbor boss quest completed.
## story_state shape: {"quests": {quest_id: {"completed": bool}}}.
## Missing keys, wrong types, and null all safely read as false.
static func should_unlock(story_state: Variant) -> bool:
	if not (story_state is Dictionary):
		return false
	var quests: Variant = (story_state as Dictionary).get("quests", {})
	if not (quests is Dictionary):
		return false
	var entry: Variant = (quests as Dictionary).get(UNLOCK_QUEST, {})
	if not (entry is Dictionary):
		return false
	return bool((entry as Dictionary).get("completed", false))


## Befriend the fox. Idempotent: unlocking an already-unlocked companion
## returns ok=true with the state unchanged. The coordinator gates this
## with should_unlock(); unlock() itself simply records the befriending.
static func unlock(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	if bool(out["unlocked"]):
		return {"ok": true, "state": out,
			"message": "%s the Ember Fox is already at your side." % String(out["name"])}
	out["unlocked"] = true
	return {"ok": true, "state": out,
		"message": "%s the Ember Fox joined your adventure!" % String(out["name"])}


# ---------------------------------------------------------------------------
# Customization (unlocked companion only)
# ---------------------------------------------------------------------------

## Passive definition {"name", "desc"} for a passive id; {} when unknown.
static func passive_def(passive_id: String) -> Dictionary:
	var pid := passive_id.strip_edges().to_lower()
	if PASSIVES.has(pid):
		return (PASSIVES[pid] as Dictionary).duplicate()
	return {}


## Switch the active passive ("crit" | "heal"). Fails cleanly (state
## unchanged) for an unknown passive or before the fox has joined.
static func set_passive(state: Dictionary, passive_id: String) -> Dictionary:
	var out := normalize_state(state)
	var pid := passive_id.strip_edges().to_lower()
	if not PASSIVES.has(pid):
		return {"ok": false, "state": out, "message": "Unknown passive: %s" % passive_id}
	if not bool(out["unlocked"]):
		return {"ok": false, "state": out,
			"message": "The Ember Fox has not joined yet — defeat the harbor boss first."}
	out["passive"] = pid
	var def: Dictionary = PASSIVES[pid]
	return {"ok": true, "state": out,
		"message": "%s will use %s (%s)." % [String(out["name"]), String(def["name"]), String(def["desc"])]}


## Rename the fox. The name is trimmed and clamped to 12 chars; an empty
## (or all-whitespace) name is rejected and the old name is kept. Fails
## cleanly before the fox has joined.
static func rename(state: Dictionary, new_name: String) -> Dictionary:
	var out := normalize_state(state)
	if not bool(out["unlocked"]):
		return {"ok": false, "state": out,
			"message": "The Ember Fox has not joined yet — defeat the harbor boss first."}
	var cleaned := new_name.strip_edges()
	if cleaned == "":
		return {"ok": false, "state": out, "message": "Name cannot be empty."}
	if cleaned.length() > NAME_MAX_LENGTH:
		cleaned = cleaned.substr(0, NAME_MAX_LENGTH).strip_edges()
	out["name"] = cleaned
	return {"ok": true, "state": out,
		"message": "Your Ember Fox is now named %s." % cleaned}


# ---------------------------------------------------------------------------
# Battle math
# ---------------------------------------------------------------------------

## Critical-chance bonus to add to the hero's base crit chance:
## +0.05 while Ember Spark is active, else 0.
static func crit_bonus(state: Dictionary) -> float:
	var clean := normalize_state(state)
	return CRIT_BONUS if bool(clean["unlocked"]) and String(clean["passive"]) == "crit" else 0.0


## HP restored each turn by Warm Embers: 3 while active, else 0.
static func heal_per_turn(state: Dictionary) -> int:
	var clean := normalize_state(state)
	return HEAL_PER_TURN if bool(clean["unlocked"]) and String(clean["passive"]) == "heal" else 0


## Apply one turn of Warm Embers healing to a hero Dictionary (GameLogic
## hero shape: "hp" / "max_hp"), mutating hero["hp"] in place. Heals
## min(3, max_hp - hp); heals 0 (message "") when the companion is locked,
## the crit passive is active, or the hero is at full HP or fallen.
## Returns {"healed": int, "message": String}.
static func apply_turn_heal(state: Dictionary, hero: Dictionary) -> Dictionary:
	var amount := heal_per_turn(state)
	if amount <= 0 or hero.is_empty():
		return {"healed": 0, "message": ""}
	var max_hp := maxi(int(hero.get("max_hp", 0)), 0)
	var hp := int(hero.get("hp", 0))
	if max_hp <= 0 or hp <= 0 or hp >= max_hp:
		return {"healed": 0, "message": ""}
	var healed := mini(amount, max_hp - hp)
	hero["hp"] = hp + healed
	return {"healed": healed,
		"message": "%s's Warm Embers restore %d HP." % [String(normalize_state(state)["name"]), healed]}


# ---------------------------------------------------------------------------
# Portrait / panel text
# ---------------------------------------------------------------------------

## Display lines for the companion portrait panel. Locked lines tease the
## unlock and preview both passives; unlocked lines name the fox, show the
## active passive, and name the passive it can switch to.
static func portrait_lines(state: Dictionary) -> Array:
	var clean := normalize_state(state)
	if not bool(clean["unlocked"]):
		return [
			"Ember Fox",
			"A shy ember fox watches from the harbor shadows.",
			"Defeat the harbor boss to befriend it.",
			"Passives: Ember Spark (+5% critical chance) or Warm Embers (heal 3 HP each turn).",
		]
	var active: Dictionary = PASSIVES[String(clean["passive"])]
	var other_id := "heal" if String(clean["passive"]) == "crit" else "crit"
	var other: Dictionary = PASSIVES[other_id]
	var fox_name := String(clean["name"])
	return [
		"%s the Ember Fox" % fox_name,
		"Passive: %s — %s" % [String(active["name"]), String(active["desc"])],
		"%s trots at your side, tail glowing like a little lantern." % fox_name,
		"Switch to %s (%s) any time from the companion panel." % [String(other["name"]), String(other["desc"])],
	]
