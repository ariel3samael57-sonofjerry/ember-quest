extends SceneTree
## Ember Quest v4 — Play Store phone screenshots (Worker D).
##
## Captures the six store shots at 1080x2400:
##   store-1-title.png    title screen
##   store-2-map.png      world map (area select)
##   store-3-shop.png     shop
##   store-4-boss.png     boss battle intro
##   store-5-frost.png    Frost Hollow battle
##   store-6-victory.png  victory tally
##
## COORDINATOR: run AFTER v4 integration (map/shop/boss wiring in battle.gd):
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1080x2400 -s play/capture_store_screenshots.gd
## Outputs land in res://play/. Upload store-*.png to Play Console
## (phone screenshots; 2-8 allowed, these six are the set).
##
## Integration tolerance: battle methods _show_map / _show_shop /
## _start_boss_battle are called only behind has_method() guards. If they
## do not exist yet, the script falls back to overlaying MapScreen /
## ShopScreen directly and to a GameLogic.boss_enemy() setup, so it still
## produces a full set pre-integration (map/shop/boss shots will reflect
## the standalone screens rather than final in-game framing — re-run after
## integration for the upload set). If the integrated methods take
## arguments, adjust the three guarded call sites below.
##
## Note: under headless software GL each frame is slow; the full run takes
## minutes. Per-phase frame caps keep it from hanging forever.

var battle: Node
var frame := 0
var phase := 0
var phase_frame := 0
var attacks := 0
var overlay: CanvasLayer


func _initialize() -> void:
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)


func _process(_delta: float) -> bool:
	frame += 1
	phase_frame += 1
	if frame > 30000:
		print("STORE_SHOTS TIMEOUT at phase ", phase)
		return true
	match phase:
		0: # title
			if phase_frame == 40:
				_shot("store-1-title.png")
				_seed_progress()
				_next(1)
		1: # map
			if phase_frame == 5:
				_show_map()
			elif phase_frame == 80:
				_shot("store-2-map.png")
				_hide_overlay()
				_next(2)
		2: # shop
			if phase_frame == 5:
				_show_shop()
			elif phase_frame == 80:
				_shot("store-3-shop.png")
				_hide_overlay()
				_next(3)
		3: # boss intro
			if phase_frame == 5:
				_start_boss()
			elif phase_frame == 160:
				_shot("store-4-boss.png")
				_next(4)
		4: # frost battle
			if phase_frame == 5:
				_start_frost_battle()
			elif phase_frame == 170:
				_shot("store-5-frost.png")
				# Speed up the fight to the victory tally.
				if "speed_mult" in battle:
					battle.set("speed_mult", 2.0)
				Engine.time_scale = 2.0
				attacks = 0
				_next(5)
		5: # fight to victory
			if battle.logic.battle_over():
				_next(6)
			elif not battle.get("busy") and attacks < 60:
				attacks += 1
				battle.call("_on_action", "attack")
			elif phase_frame > 6000:
				print("STORE_SHOTS victory fight stalled, shooting anyway")
				_next(6)
		6: # victory tally (let the count-up finish)
			if phase_frame == 120:
				_shot("store-6-victory.png")
				print("STORE_SHOTS DONE victory=", battle.logic.victory(), " attacks=", attacks)
				return true
	return false


func _next(p: int) -> void:
	phase = p
	phase_frame = 0


func _shot(fname: String) -> void:
	var img := root.get_texture().get_image()
	var err := img.save_png("res://play/" + fname)
	print("STORE_SHOT ", fname, " err=", err, " size=", img.get_size())


# ---------------------------------------------------------------- staging

func _seed_progress() -> void:
	# Make map/shop/boss shots look lived-in: two bosses down, Frost current.
	var logic: Object = battle.get("logic")
	if logic == null:
		return
	if "bosses_defeated" in logic:
		logic.set("bosses_defeated", 2)
	if "current_area" in logic:
		logic.set("current_area", "frost")
	if "victories" in logic:
		logic.set("victories", 9)


func _show_map() -> void:
	if battle.has_method("_show_map"):
		battle.call("_show_map")
		return
	# Fallback: overlay the standalone MapScreen with a demo state.
	overlay = CanvasLayer.new()
	root.add_child(overlay)
	var map := MapScreen.new()
	var ctrl := map.build({
		"current_area": "frost",
		"victories": 9,
		"bosses_defeated": 2,
		"unlocked": ["glade", "caves", "frost"],
		"cleared": ["glade", "caves"],
	})
	ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(ctrl)
	print("STORE_SHOTS map: fallback MapScreen overlay (no _show_map yet)")


func _show_shop() -> void:
	if battle.has_method("_show_shop"):
		battle.call("_show_shop")
		return
	# Fallback: overlay the standalone ShopScreen with a demo state.
	overlay = CanvasLayer.new()
	root.add_child(overlay)
	var shop := ShopScreen.new()
	var ctrl := shop.build({
		"gold": 450,
		"potions": 3,
		"elixirs": 1,
		"inventory": {"potion": 3, "elixir": 1, "whetstone": 1, "gem": 2, "shard": 4},
	})
	ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(ctrl)
	print("STORE_SHOTS shop: fallback ShopScreen overlay (no _show_shop yet)")


func _hide_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	elif battle.has_method("_show_title"):
		# Integrated path: return to title so the next stage starts clean.
		battle.call("_show_title")


func _start_boss() -> void:
	if battle.has_method("_start_boss_battle"):
		battle.call("_start_boss_battle")
		return
	# Fallback: Guardian boss in the Citadel via GameLogic (capture.gd pattern).
	battle.call("_begin_from_title", "citadel")
	battle.logic.set("enemy", GameLogic.boss_enemy(2, 6, "citadel"))
	battle.logic.set("_battle_prepared", true)
	battle.call("_new_battle")
	print("STORE_SHOTS boss: fallback boss_enemy setup (no _start_boss_battle yet)")


func _start_frost_battle() -> void:
	battle.call("_begin_from_title", "frost")
	battle.logic.set("enemy", GameLogic.make_enemy("frost_wolf", 5, "frost"))
	battle.logic.set("_battle_prepared", true)
	battle.call("_new_battle")
