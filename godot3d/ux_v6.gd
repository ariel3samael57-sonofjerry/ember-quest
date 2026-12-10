extends RefCounted
class_name UxV6

## Ember Quest v6 — UX overhaul helpers (pure logic, no scenes/UI).
## Design resolution 1080x2400; all sizes below are in design pixels at
## that resolution. battle.gd consumes this API for the v6 battle screen,
## onboarding tutorial, tooltips/badges, and settings normalization.
##
## Contents:
##   - Touch-target sizes + button palette (darkened so white text keeps
##     WCAG contrast; verify with contrast_ratio()).
##   - damage_preview(): mirrors GameLogic._strike exactly (same
##     multipliers, weapon bonus, chill/shock penalties, crit floor) so
##     the preview text never lies about the real hit.
##   - enemy_intent(): what the foe will do next, in priority order
##     (defeated > boss nova > enraged > wounded boss > burning > strike).
##   - status_chips(): BURN/CHILL/SHOCK/ENRAGED/NOVA NEXT labels.
##     Plain ASCII text only — the Doogee font lacks emoji glyphs.
##   - Tutorial: 3-step first-battle onboarding (attack, fireburst,
##     potion-or-defend).
##   - normalize_ux_settings(): safe coercion for saved UX settings.
##   - audit_touch_targets(): flags controls below the minimum touch size.

# ---------------------------------------------------------------------------
# Touch-target sizes (design px @ 1080x2400)
# ---------------------------------------------------------------------------
const BATTLE_BTN_H := 232.0 # battle action buttons (3x2 grid)
const BATTLE_BTN_FONT := 58 # battle action button font size
const MIN_TOUCH := 120.0 # minimum touch target height/width anywhere
const TOP_BTN_H := 120.0 # top-bar buttons (pause, settings, ...)
const NAV_BTN_H := 132.0 # bottom navigation buttons
const START_BTN_H := 160.0 # title-screen start/continue buttons
const ROW_H := 216.0 # list rows (shop, quests, hero gear)
const SWATCH := 118.0 # customization color swatches (square)
const SETTING_TOGGLE_H := 144.0 # settings toggle rows
const SLIDER_H := 120.0 # settings sliders
const PAUSE_BTN_H := 190.0 # pause-menu buttons

# ---------------------------------------------------------------------------
# Palette — darkened so white button text keeps WCAG contrast.
# ---------------------------------------------------------------------------
const COL_ATTACK := Color(0.76, 0.36, 0.04)
const COL_QUICK := Color(0.22, 0.38, 0.72)
const COL_FIREBURST := Color(0.72, 0.18, 0.08)
const COL_EVADE := Color(0.2, 0.5, 0.32)
const COL_DEFEND := Color(0.32, 0.34, 0.48)
const COL_POTION := Color(0.48, 0.22, 0.55)
const COL_PRIMARY := Color(0.76, 0.36, 0.04)
const COL_CLOSE := Color(0.35, 0.2, 0.14)

## Battle action key -> button color.
const BATTLE_COLORS := {
	"attack": COL_ATTACK,
	"quick": COL_QUICK,
	"fireburst": COL_FIREBURST,
	"evade": COL_EVADE,
	"defend": COL_DEFEND,
	"potion": COL_POTION,
}

## Screens that carry a "new" badge until first visited.
const BADGE_SCREENS: Array[String] = ["map", "shop", "hero", "quests", "modes", "custom"]

## First-visit tooltip per screen (kid-safe, one or two short sentences).
const TOOLTIPS := {
	"map": "Pick a place to explore. New places open up as you win battles!",
	"shop": "Spend gold on potions and stronger gear. Potions heal you in battle.",
	"hero": "See your hero's strength and gear. Level up to grow stronger!",
	"quests": "Finish quests to earn gold and gems. Claim rewards when a quest is done!",
	"modes": "Try special challenges like Endless waves and Boss Rush. Beat your best score!",
	"custom": "Change how your hero looks. Pick colors and styles you like!",
}


# ---------------------------------------------------------------------------
# Color contrast (WCAG 2.x)
# ---------------------------------------------------------------------------

## WCAG relative luminance of an sRGB color, in [0, 1].
static func relative_luminance(c: Color) -> float:
	return 0.2126 * _srgb_to_linear(c.r) + 0.7152 * _srgb_to_linear(c.g) + 0.0722 * _srgb_to_linear(c.b)


## WCAG contrast ratio between two colors, in [1, 21]. Order-independent.
static func contrast_ratio(fg: Color, bg: Color) -> float:
	var l_fg := relative_luminance(fg)
	var l_bg := relative_luminance(bg)
	var lighter := maxf(l_fg, l_bg)
	var darker := minf(l_fg, l_bg)
	return (lighter + 0.05) / (darker + 0.05)


static func _srgb_to_linear(channel: float) -> float:
	var c := clampf(channel, 0.0, 1.0)
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


# ---------------------------------------------------------------------------
# Battle previews
# ---------------------------------------------------------------------------

## Preview of one player action: {base: int, crit: int, text: String}.
## Strike math mirrors GameLogic._strike exactly: multipliers attack 1.0 /
## quick 1.8 / fireburst 1.4 (GameLogic.QUICK_STRIKE_MULTIPLIER /
## FIREBURST_MULTIPLIER), +0.25 ability bonus for Starforged Blade quick
## strikes and Flamebrand firebursts, chill x0.75 / shock x0.85 penalties,
## crit = max(int(base * 1.5 * mode_crit_mult), base + 1). Non-strike
## actions report base/crit 0 with an explanatory text.
## hero keys: attack, weapon, hp, max_hp, potions. enemy key: defense.
static func damage_preview(action: String, hero: Dictionary, enemy: Dictionary, crit_chance: float, chill_turns: int, shock_turns: int, mode_crit_mult: float = 1.0) -> Dictionary:
	var key := action.strip_edges().to_lower()
	if key == "quick_strike":
		key = "quick"
	if key == "defend":
		return {"base": 0, "crit": 0, "text": "Defend: halves the next enemy hit"}
	if key == "evade":
		return {"base": 0, "crit": 0, "text": "Evasive Roll: the next enemy strike misses"}
	if key == "potion":
		if int(hero.get("potions", 0)) <= 0:
			return {"base": 0, "crit": 0, "text": "Potion: none left"}
		var heal := mini(35, int(hero.get("max_hp", 0)) - int(hero.get("hp", 0))) # GameLogic.POTION_HEAL
		if heal <= 0:
			return {"base": 0, "crit": 0, "text": "Potion: HP already full"}
		return {"base": heal, "crit": 0, "text": "Potion: heals %d HP" % heal}
	if key != "attack" and key != "quick" and key != "fireburst":
		return {"base": 0, "crit": 0, "text": ""}

	var multiplier := 1.0
	var label := "Attack"
	if key == "quick":
		multiplier = 1.8
		label = "Quick Strike"
	elif key == "fireburst":
		multiplier = 1.4
		label = "Fireburst"
	var weapon := String(hero.get("weapon", ""))
	var ability_bonus := 0.0
	if key == "quick" and weapon == "Starforged Blade":
		ability_bonus = 0.25
	elif key == "fireburst" and weapon == "Flamebrand":
		ability_bonus = 0.25
	var chill_penalty := 0.75 if chill_turns > 0 else 1.0
	var shock_penalty := 0.85 if shock_turns > 0 else 1.0
	var raw := maxi(int(hero.get("attack", 0)) - int(enemy.get("defense", 0)), 1)
	var base := maxi(int(raw * (multiplier + ability_bonus) * chill_penalty * shock_penalty), 1)
	var crit := maxi(int(base * 1.5 * mode_crit_mult), base + 1)
	var pct := int(round(clampf(crit_chance, 0.0, 1.0) * 100.0))
	return {"base": base, "crit": crit, "text": "%s: %d damage (crit %d, %d%% chance)" % [label, base, crit, pct]}


## What the enemy will do on its next turn:
## {icon: String, text: String, severity: int, expected_damage: int}.
## Severity 2 = danger (icon "!"), 1 = caution (icon "i"), 0 = normal.
## Boss nova lands every 3rd enemy turn (GameLogic.BOSS_NOVA_PERIOD), so
## it is next when (enemy_turn_count + 1) % 3 == 0, and hits for raw * 2
## unguarded (GameLogic.enemy_turn). expected_damage is the unguarded,
## undodged strike value: raw = max(enemy attack - hero defense, 1).
## hero key: defense. enemy keys: hp, max_hp, attack, is_boss, enraged.
static func enemy_intent(enemy: Dictionary, hero: Dictionary, enemy_turn_count: int, burn_turns: int) -> Dictionary:
	var hp := int(enemy.get("hp", 0))
	if hp <= 0:
		return {"icon": "", "text": "Defeated", "severity": 0, "expected_damage": 0}
	var raw := maxi(int(enemy.get("attack", 0)) - int(hero.get("defense", 0)), 1)
	var is_boss := bool(enemy.get("is_boss", false))
	if is_boss and (enemy_turn_count + 1) % 3 == 0:
		return {"icon": "!", "text": "Charging %s — Defend or Evade!" % GameLogic.boss_move_name(enemy),
			"severity": 2, "expected_damage": raw * 2}
	if bool(enemy.get("enraged", false)):
		return {"icon": "!", "text": "ENRAGED — attacks hit harder!", "severity": 2, "expected_damage": raw}
	var max_hp := int(enemy.get("max_hp", 0))
	if is_boss and max_hp > 0 and float(hp) < 0.30 * float(max_hp):
		return {"icon": "i", "text": "Wounded — may enrage soon", "severity": 1, "expected_damage": raw}
	if burn_turns > 0:
		return {"icon": "i", "text": "Burning — takes burn damage each turn", "severity": 1, "expected_damage": raw}
	return {"icon": "", "text": "Will strike for about %d" % raw, "severity": 0, "expected_damage": raw}


## Status chips for the battle HUD: [{text: String, color: Color}].
## Text is plain ASCII (no emoji — the Doogee font lacks them). Chip
## colors are darkened like the button palette for white-text contrast.
static func status_chips(burn_turns: int, chill_turns: int, shock_turns: int, boss_enraged: bool, nova_next: bool) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if burn_turns > 0:
		chips.append({"text": "BURN x%d" % burn_turns, "color": COL_ATTACK})
	if chill_turns > 0:
		chips.append({"text": "CHILL x%d" % chill_turns, "color": Color(0.25, 0.5, 0.75)})
	if shock_turns > 0:
		chips.append({"text": "SHOCK x%d" % shock_turns, "color": Color(0.72, 0.56, 0.05)})
	if boss_enraged:
		chips.append({"text": "ENRAGED", "color": COL_FIREBURST})
	if nova_next:
		chips.append({"text": "NOVA NEXT", "color": COL_POTION})
	return chips


## HP-bar tick positions as fractions of max HP (quarter marks).
static func hp_tick_fractions() -> Array[float]:
	var ticks: Array[float] = [0.25, 0.5, 0.75]
	return ticks


## Auto-battle action choice: heal when hurt, else the strongest strike.
static func auto_action(hero_hp: int, hero_max: int, potions: int, can_fireburst: bool) -> String:
	if potions > 0 and float(hero_hp) < 0.35 * float(hero_max):
		return "potion"
	if can_fireburst:
		return "fireburst"
	return "attack"


# ---------------------------------------------------------------------------
# UX settings
# ---------------------------------------------------------------------------

## One-hand mode: "off" / "left" / "right" (default "off").
static func validate_one_hand(v: String) -> String:
	var s := v.strip_edges().to_lower()
	return s if s == "off" or s == "left" or s == "right" else "off"


## Screen orientation: "portrait" / "landscape" / "auto" (default "portrait").
static func validate_orientation(v: String) -> String:
	var s := v.strip_edges().to_lower()
	return s if s == "portrait" or s == "landscape" or s == "auto" else "portrait"


## Coerces a raw (e.g. JSON-loaded) settings Dictionary into the v6 UX
## settings shape, with safe types and defaults:
## {one_hand: "off", orientation: "portrait", auto_battle: false,
##  confirm_quit: false, tutorial_done: false, tooltips_seen: {},
##  visited: {}}. Unknown keys are dropped.
static func normalize_ux_settings(d: Dictionary) -> Dictionary:
	return {
		"one_hand": validate_one_hand(String(d.get("one_hand", "off"))),
		"orientation": validate_orientation(String(d.get("orientation", "portrait"))),
		"auto_battle": _coerce_bool(d.get("auto_battle", false)),
		"confirm_quit": _coerce_bool(d.get("confirm_quit", false)),
		"tutorial_done": _coerce_bool(d.get("tutorial_done", false)),
		"tooltips_seen": _coerce_bool_dict(d.get("tooltips_seen", {})),
		"visited": _coerce_bool_dict(d.get("visited", {})),
	}


## First-visit tooltip for a screen, or "" when the screen has none.
static func tooltip_for(screen: String) -> String:
	return String(TOOLTIPS.get(screen, ""))


static func _coerce_bool(v: Variant, default: bool = false) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return int(v) != 0
	if v is String:
		var s := (v as String).strip_edges().to_lower()
		if s == "true" or s == "1" or s == "yes":
			return true
		if s == "false" or s == "0" or s == "no" or s == "":
			return false
	return default


## String-keyed bool map (screen -> seen/visited); non-Dictionary input
## becomes {}. Keys are stringified, values coerced with _coerce_bool.
static func _coerce_bool_dict(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		var d: Dictionary = v
		for k in d:
			out[String(k)] = _coerce_bool(d[k])
	return out


# ---------------------------------------------------------------------------
# Touch-target audit
# ---------------------------------------------------------------------------

## Walks the tree under root (root included) and returns one violation
## string per undersized interactive control: "%s h=%.0f" % [path, h]
## when the effective height is below min_h, and "%s w=%.0f" for Buttons
## whose custom_minimum_size.x is set (> 0) but below min_h. Effective
## height = max(custom_minimum_size.y, size.y when inside the tree).
## Hidden controls are audited too (visible or not).
static func audit_touch_targets(root: Node, min_h: float = MIN_TOUCH) -> Array[String]:
	var violations: Array[String] = []
	if root == null:
		return violations
	_audit_node(root, min_h, violations)
	return violations


static func _audit_node(node: Node, min_h: float, violations: Array[String]) -> void:
	if node is Button or node is HSlider or node is LineEdit or node is CheckBox:
		var c := node as Control
		var h := c.custom_minimum_size.y
		if c.is_inside_tree():
			h = maxf(h, c.size.y)
		var label := str(c.get_path()) if c.is_inside_tree() else String(c.name)
		if h < min_h:
			violations.append("%s h=%.0f" % [label, h])
		if node is Button:
			var w := c.custom_minimum_size.x
			if w > 0.0 and w < min_h:
				violations.append("%s w=%.0f" % [label, w])
	for child in node.get_children():
		_audit_node(child, min_h, violations)


# ---------------------------------------------------------------------------
# First-battle tutorial
# ---------------------------------------------------------------------------

## Three-step onboarding: ATTACK, then FIREBURST, then POTION (or DEFEND
## when healthy). battle.gd highlights target_action(), shows prompt(),
## and feeds every player action key to on_action(). Skippable at any
## point; finishing or skipping sets step to STEP_DONE.
class Tutorial:
	extends RefCounted

	const STEP_ATTACK := 0
	const STEP_FIREBURST := 1
	const STEP_POTION := 2
	const STEP_DONE := 3

	var step: int = STEP_ATTACK
	var active: bool = false
	var skipped: bool = false


	func start() -> void:
		step = STEP_ATTACK
		active = true
		skipped = false


	func skip() -> void:
		active = false
		skipped = true
		step = STEP_DONE


	func is_done() -> bool:
		return not active or step >= STEP_DONE


	## Action key the current step wants tapped ("" when done).
	func target_action() -> String:
		match step:
			STEP_ATTACK:
				return "attack"
			STEP_FIREBURST:
				return "fireburst"
			STEP_POTION:
				return "potion"
		return ""


	## Coach line for the current step.
	func prompt() -> String:
		match step:
			STEP_ATTACK:
				return "Welcome, hero! Tap ATTACK to strike the foe."
			STEP_FIREBURST:
				return "Great hit! Now try FIREBURST — big damage, then it recharges."
			STEP_POTION:
				return "Well done! Hurt? Tap POTION to heal. Healthy? Tap DEFEND instead."
		return "You're ready — good luck, hero!"


	## Feeds one player action key ("attack", "fireburst", ...). Returns
	## true when the key completed the current step (and advanced it).
	func on_action(key: String) -> bool:
		if not active:
			return false
		match step:
			STEP_ATTACK:
				if key == "attack":
					step = STEP_FIREBURST
					return true
			STEP_FIREBURST:
				if key == "fireburst":
					step = STEP_POTION
					return true
			STEP_POTION:
				if key == "potion" or key == "defend":
					step = STEP_DONE
					active = false
					return true
		return false


	func progress_text() -> String:
		if is_done():
			return "Tutorial complete"
		return "Tutorial %d/3" % mini(step + 1, 3)
