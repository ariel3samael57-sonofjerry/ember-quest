extends Node3D
## Ember Quest Godot 3D prototype — battle scene built entirely in code.
## Improvement pass (2026-12-10): characters first — unified materials/palette,
## 3/4 heroic facing, feet planted, per-character identity accents (knight plume
## + cape + bigger sword, goblin ears/dagger, glossy slime + core, ember wolf,
## obsidian warden mage), layered stage, ghost HP bars, turn banners, juice.
## Logic: GameLogic (game_logic.gd, ported from Kotlin BattleEngine).

const ASSET_HERO := "res://assets/hero.glb"
# v3: assets keyed by enemy family id (logic.current_enemy_id()), with
# fallbacks resolved in _enemy_asset() when optional models are absent.
const ENEMY_ASSETS := {
	"moss_slime": "res://assets/slime.glb",
	"cave_goblin": "res://assets/goblin_true.glb",
	"ember_wolf": "res://assets/wolf.glb",
	"obsidian_warden": "res://assets/warden_mage.glb",
	"ember_imp": "res://assets/imp.glb",
	"stone_golem": "res://assets/golem.glb",
	# v4 roster (assets per GameLogic.FAMILY_MODELS; restyles in _style_character)
	"frost_slime": "res://assets/slime.glb",
	"frost_wolf": "res://assets/wolf.glb",
	"ice_golem": "res://assets/golem.glb",
	"frost_acolyte": "res://assets/warden_mage.glb",
	"ash_hound": "res://assets/wolf.glb",
	"magma_imp": "res://assets/imp.glb",
	"ridge_drake_whelp": "res://assets/drake_whelp.glb",
	"citadel_sentinel": "res://assets/sentinel.glb",
	"void_acolyte": "res://assets/warden_mage.glb",
	"warden_elite": "res://assets/warden_mage.glb",
	# v4 bosses (GameLogic.BOSS_MODELS)
	"boss_frost": "res://assets/golem.glb",
	"boss_storm": "res://assets/drake_whelp.glb",
	"boss_guardian": "res://assets/warden_mage.glb",
	# v7 Chapter 2 roster + bosses
	"tide_crab": "res://assets/spider.glb",
	"harbor_wraith": "res://assets/warden_mage.glb",
	"pearl_golem": "res://assets/golem.glb",
	"page_wraith": "res://assets/warden_mage.glb",
	"ink_imp": "res://assets/imp.glb",
	"tome_sentinel": "res://assets/sentinel.glb",
	"comet_sprite": "res://assets/imp.glb",
	"star_wolf": "res://assets/wolf.glb",
	"meteor_golem": "res://assets/golem.glb",
	"boss_tide": "res://assets/drake_whelp.glb",
	"boss_star": "res://assets/warden_mage.glb",
}
const ENEMY_ASSET_FALLBACKS := {
	"cave_goblin": "res://assets/goblin.glb",
	"ember_imp": "res://assets/skeleton.glb",
	"stone_golem": "res://assets/warden_mage.glb",
	"ridge_drake_whelp": "res://assets/imp.glb",
	"boss_storm": "res://assets/imp.glb",
	"citadel_sentinel": "res://assets/warden_mage.glb",
}
const ENEMY_HEIGHTS := {
	"moss_slime": 1.02,
	"cave_goblin": 1.38,
	"ember_wolf": 1.2,
	"obsidian_warden": 2.45,
	"ember_imp": 1.15,
	"stone_golem": 2.6,
	"frost_slime": 1.02,
	"frost_wolf": 1.2,
	"ice_golem": 2.6,
	"frost_acolyte": 2.1,
	"ash_hound": 1.15,
	"magma_imp": 1.15,
	"ridge_drake_whelp": 1.6,
	"citadel_sentinel": 2.3,
	"void_acolyte": 2.1,
	"warden_elite": 2.6,
	"boss_frost": 4.1,
	"boss_storm": 3.5,
	"boss_guardian": 3.2,
	"tide_crab": 1.1,
	"harbor_wraith": 2.2,
	"pearl_golem": 2.7,
	"page_wraith": 2.2,
	"ink_imp": 1.15,
	"tome_sentinel": 2.4,
	"comet_sprite": 1.15,
	"star_wolf": 1.25,
	"meteor_golem": 2.8,
	"boss_tide": 3.8,
	"boss_star": 3.6,
}
const ENEMY_NAMES := {
	"moss_slime": "Moss Slime",
	"cave_goblin": "Cave Goblin",
	"ember_wolf": "Ember Wolf",
	"obsidian_warden": "Obsidian Warden",
	"ember_imp": "Ember Imp",
	"stone_golem": "Stone Golem",
	"frost_slime": "Frost Slime",
	"frost_wolf": "Frost Wolf",
	"ice_golem": "Ice Golem",
	"frost_acolyte": "Frost Acolyte",
	"ash_hound": "Ash Hound",
	"magma_imp": "Magma Imp",
	"ridge_drake_whelp": "Drake Whelp",
	"citadel_sentinel": "Citadel Sentinel",
	"void_acolyte": "Void Acolyte",
	"warden_elite": "Warden Elite",
	"boss_frost": "Frost Colossus",
	"boss_storm": "Storm Drake",
	"boss_guardian": "Guardian",
	"tide_crab": "Tide Crab",
	"harbor_wraith": "Harbor Wraith",
	"pearl_golem": "Pearl Golem",
	"page_wraith": "Page Wraith",
	"ink_imp": "Ink Imp",
	"tome_sentinel": "Tome Sentinel",
	"comet_sprite": "Comet Sprite",
	"star_wolf": "Star Wolf",
	"meteor_golem": "Meteor Golem",
	"boss_tide": "Tide Leviathan",
	"boss_star": "Starfall Warden",
}
const AREA_GLADE := "glade"
const AREA_CAVES := "caves"
const AREA_FROST := "frost"
const AREA_RIDGE := "ridge"
const AREA_CITADEL := "citadel"
# Logic area ids in progression order (progression.gd calls ridge "peak").
const AREA_ORDER := ["glade", "caves", "frost", "ridge", "citadel", "harbor", "library", "summit"] # v7: + Chapter 2
const AUDIO_FILES := {
	"swing": "res://assets/audio/swing.ogg",
	"hit": "res://assets/audio/hit.ogg",
	"crit": "res://assets/audio/crit.ogg",
	"quick": "res://assets/audio/quick.ogg",
	"fireburst_charge": "res://assets/audio/fireburst_charge.ogg",
	"fireburst": "res://assets/audio/fireburst.ogg",
	"explosion": "res://assets/audio/explosion.ogg",
	"heal": "res://assets/audio/heal.ogg",
	"potion": "res://assets/audio/potion.ogg",
	"click": "res://assets/audio/click.ogg",
	"ui_confirm": "res://assets/audio/ui_confirm.ogg",
	"ui_back": "res://assets/audio/ui_back.ogg",
	"victory": "res://assets/audio/victory.ogg",
	"defeat": "res://assets/audio/defeat.ogg",
	"enemy_death": "res://assets/audio/enemy_death.ogg",
	"levelup": "res://assets/audio/levelup.ogg",
	"defend": "res://assets/audio/defend.ogg",
	"evade": "res://assets/audio/evade.ogg",
	"hero_hurt": "res://assets/audio/hero_hurt.ogg",
	"coin": "res://assets/audio/coin.ogg",
	"slime_splat": "res://assets/audio/slime_splat.ogg",
	"goblin_stab": "res://assets/audio/goblin_stab.ogg",
	"wolf_bite": "res://assets/audio/wolf_bite.ogg",
	"warden_zap": "res://assets/audio/warden_zap.ogg",
	"imp_cackle": "res://assets/audio/imp_cackle.ogg",
	"golem_slam": "res://assets/audio/golem_slam.ogg",
	"slime_death": "res://assets/audio/slime_death.ogg",
	"goblin_death": "res://assets/audio/goblin_death.ogg",
	"wolf_death": "res://assets/audio/wolf_death.ogg",
	"warden_death": "res://assets/audio/warden_death.ogg",
	"imp_death": "res://assets/audio/imp_death.ogg",
	"golem_death": "res://assets/audio/golem_death.ogg",
	"ambient_forest": "res://assets/audio/ambient_forest.ogg",
	"ambient_cavern": "res://assets/audio/ambient_cavern.ogg",
	"music_battle": "res://assets/audio/music_battle.ogg",
	"music_cavern": "res://assets/audio/music_cavern.ogg",
	"music_title": "res://assets/audio/music_title.ogg",
	"music_frost": "res://assets/audio/music_frost.ogg",
	"music_peak": "res://assets/audio/music_peak.ogg",
	"music_citadel": "res://assets/audio/music_citadel.ogg",
	"music_boss": "res://assets/audio/music_boss.ogg",
	"music_map": "res://assets/audio/music_map.ogg",
	"music_harbor": "res://assets/audio/music_harbor.ogg",
	"music_library": "res://assets/audio/music_library.ogg",
	"music_summit": "res://assets/audio/music_summit.ogg",
}
const HERO_HEIGHT := 2.0
const HERO_POS := Vector3(-1.2, 0.0, 0.0)
const ENEMY_POS := Vector3(1.2, 0.0, 0.0)
const HERO_FACE_DEG := 66.0
const ENEMY_FACE_DEG := -66.0

var logic: GameLogic
var hero_node: Node3D
var enemy_node: Node3D
var hero_inst: Node3D
var enemy_inst: Node3D
var hero_anim: AnimationPlayer
var enemy_anim: AnimationPlayer
var hero_home := HERO_POS
var enemy_home := ENEMY_POS
var hero_blob: MeshInstance3D
var enemy_blob: MeshInstance3D
var camera: Camera3D
var cam_base_pos := Vector3(0.0, 2.55, 9.6)
var cam_look := Vector3(0.0, 0.15, 0.0)
var shake_amp := 0.0
var wolf_skel: Skeleton3D
var wolf_tail_bones: Array[int] = []
var hero_cape: Node3D
var hero_sword: Node3D
var cd_overlays: Dictionary = {}
var confetti_particles: GPUParticles3D
var dust_particles: GPUParticles3D
var busy := false
var buttons_locked := true
var rng := RandomNumberGenerator.new()
var idle_tweens: Array[Tween] = []
var hit_particles: GPUParticles3D
var heal_particles: GPUParticles3D
var burst_particles: GPUParticles3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var rim_light: SpotLight3D
var lineup_nodes: Array[Node3D] = []
var warden_rune: MeshInstance3D
var warden_orb: MeshInstance3D
var warden_core: MeshInstance3D
var hero_plume: MeshInstance3D
var elapsed := 0.0
# v3 state
var stage_root: Node3D
var stage_area := AREA_GLADE
var scene_cache: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var audio_streams: Dictionary = {}
var muted := false
var speed_mult := 1.0
var combo := 0
var combo_label: Label
var hit_flash: ColorRect
var enemy_hp_holder: Control
var pause_panel: PanelContainer
var battle_started := false
var save_loaded := false
var lava_lights: Array[OmniLight3D] = []
var title_area := AREA_GLADE
var reset_armed := false
var _area_button: Button
var _speed_button: Button
var _sound_button: Button
var _title_area_label: Label
var _title_save_label: Label
var enemy_plate: HBoxContainer
var hero_cape_cloth: MeshInstance3D

# UI refs
var ui_layer: CanvasLayer
var ui_root: Control
var enemy_name_label: Label
var medallion_label: Label
var enemy_hp_bar: ProgressBar
var enemy_hp_ghost: ProgressBar
var enemy_hp_text: Label
var hero_hp_bar: ProgressBar
var hero_hp_ghost: ProgressBar
var hero_hp_text: Label
var log_label: RichTextLabel
var gold_label: Label
var banner_label: Label
var turn_label: Label
var vignette: TextureRect
var buttons: Dictionary = {}
var next_button: Button
var title_panel: PanelContainer
var title_glow_tween: Tween
var ghost_tweens: Array[Tween] = []

# v4 systems
var prog: Progression
var a11y: Accessibility
var map_screen: MapScreen
var shop_screen: ShopScreen
var hero_screen: HeroScreen
var levelup_panel: Control
var result_panel: PanelContainer
var fade_rect: ColorRect
var xp_bar: ProgressBar
var xp_text: Label
var inv_strip: Control
var boss_mode := false
var boss_enraged_visual := false
var _pre_gold := 0
var _pre_gems := 0
var _pre_xp := 0
var _pre_level := 1
var _v4_shards: Array = []
var _v4_aurora: Array = []
var _v4_stage_env: Dictionary = {}
var _a11y_btns: Dictionary = {}

# v5 systems
var story_state: Dictionary = {}
var modes_bests: Dictionary = {}
var custom: Dictionary = {}
var combo_tracker: PolishV5.ComboTracker
var music_v5: MusicV5
var active_mode := "" # "", "endless", "daily", "boss_rush"
var endless_run: Dictionary = {}
var daily_run: Dictionary = {}
var rush_run: Dictionary = {}
var mode_hud: Label
var story_panel: PanelContainer
var quest_panel: PanelContainer
var modes_panel: PanelContainer
var custom_panel: Control
var settings_panel: PolishV5.SettingsPanel
var pause_menu: PolishV5.PauseMenu
var ending_panel: PanelContainer
var _story_page := 0
var _story_ending := false
var _quest_notes: Array = []
var _mode_note := ""
var _heartbeat_acc := 0.0
var _last_enemy_id := ""

# v6 UX state
var one_hand := "off"
var orientation := "portrait"
var auto_battle := false
var confirm_quit := false
var tutorial_done := false
var tooltips_seen: Dictionary = {}
var visited_screens: Dictionary = {}
var tutorial: UxV6.Tutorial
var intent_label: Label
var status_row: HBoxContainer
var preview_label: Label
var tutorial_bar: PanelContainer
var tutorial_prompt: Label
var tutorial_progress: Label
var toast_panel: PanelContainer
var toast_label: Label
var tooltip_panel: PanelContainer
var quit_confirm: PanelContainer
var grid_row: HBoxContainer
var action_grid: GridContainer
var grid_spacer_l: Control
var grid_spacer_r: Control
var auto_button: Button
var _auto_acc := 0.0
var _hold_key := ""
var _hold_t := 0.0
var _landscape := false
var _tutorial_highlight_tween: Tween

# v7 systems
var crafting_state: Dictionary = {}
var companion_state: Dictionary = {}
var achievements_state: Dictionary = {}
var companion_node: Node3D
var companion_anim: AnimationPlayer
var lang := "en"
var craft_panel: PanelContainer
var ach_panel: PanelContainer
var companion_panel: PanelContainer
var import_panel: PanelContainer
var _drop_note := ""
var _battle_flawless := true
var _crits_this_battle := 0
var _potions_this_battle := 0
var _story_chapter2 := false
var _fox_hop_t := 0.0

func _ready() -> void:
	rng.randomize()
	get_tree().quit_on_go_back = false # v5: back button handled in-game
	combo_tracker = PolishV5.ComboTracker.new()
	logic = GameLogic.new()
	_load_progress_v4()
	a11y = Accessibility.new()
	_refresh_crit()
	_load_settings()
	_preload_assets()
	_build_audio()
	music_v5 = MusicV5.new()
	add_child(music_v5)
	_build_environment()
	stage_root = Node3D.new()
	add_child(stage_root)
	_build_stage_for_area(logic.current_area)
	hero_node = _spawn_character(ASSET_HERO, HERO_POS, HERO_HEIGHT, true, "hero")
	hero_inst = hero_node.get_child(0) as Node3D
	hero_anim = _find_anim_player(hero_node)
	CustomizationV5.apply_customization(hero_node, custom, logic.hero_level())
	_apply_armor_tint()
	a11y.apply_outlines(hero_node, a11y.high_contrast)
	_build_particles()
	_warm_particles()
	_build_ui()
	tutorial = UxV6.Tutorial.new()
	_apply_orientation()
	_apply_one_hand()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	_start_idle(hero_node, hero_anim, true)
	_show_title()
	music_v5.play_title()
	_play_ambient(logic.current_area)
	if StoryV5.should_show_intro(story_state):
		_show_story_intro()
	elif StoryV5.should_show_chapter2_intro(story_state):
		_show_chapter2_intro()


func _preload_assets() -> void:
	scene_cache[ASSET_HERO] = load(ASSET_HERO)
	for id in ENEMY_ASSETS:
		var p := _enemy_asset(id)
		if p != "" and not scene_cache.has(p):
			scene_cache[p] = load(p)


func _enemy_asset(enemy_id: String) -> String:
	var p: String = ENEMY_ASSETS.get(enemy_id, "")
	if p != "" and ResourceLoader.exists(p):
		return p
	var fb: String = ENEMY_ASSET_FALLBACKS.get(enemy_id, "")
	if fb != "" and ResourceLoader.exists(fb):
		return fb
	return "res://assets/slime.glb"


func _warm_particles() -> void:
	for p in [hit_particles, heal_particles, burst_particles, dust_particles, confetti_particles]:
		if p:
			p.position = Vector3(0, -60, 0)
			p.restart()
			p.emitting = true


# ---------------------------------------------------------------- settings
const SETTINGS_PATH := "user://emberquest_settings.json"

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		muted = bool(parsed.get("muted", false))
		speed_mult = clampf(float(parsed.get("speed", 1.0)), 1.0, 2.0)
		music_vol = clampf(float(parsed.get("music_vol", 0.8)), 0.0, 1.0)
		sfx_vol = clampf(float(parsed.get("sfx_vol", 0.9)), 0.0, 1.0)
		var ux := UxV6.normalize_ux_settings(parsed)
		one_hand = String(ux["one_hand"])
		orientation = String(ux["orientation"])
		auto_battle = bool(ux["auto_battle"])
		confirm_quit = bool(ux["confirm_quit"])
		tutorial_done = bool(ux["tutorial_done"])
		tooltips_seen = ux["tooltips_seen"]
		visited_screens = ux["visited"]
		lang = I18nV7.normalize_lang(String(parsed.get("lang", "en")))
	Engine.time_scale = speed_mult
	AudioServer.set_bus_mute(0, muted)


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"muted": muted, "speed": speed_mult, "music_vol": music_vol, "sfx_vol": sfx_vol, "one_hand": one_hand, "orientation": orientation, "auto_battle": auto_battle, "confirm_quit": confirm_quit, "tutorial_done": tutorial_done, "tooltips_seen": tooltips_seen, "visited": visited_screens, "lang": lang}))
		f.close()


func _v7_state() -> Dictionary:
	return {"crafting": crafting_state, "companion": companion_state, "achievements": achievements_state}


func _save_progress() -> void:
	Progression.save_file(GameLogic.SAVE_PATH, logic.hero, prog.state_dict(), logic.inventory, logic.bosses_defeated, logic.current_area, logic.quests, logic.story_chapter, logic.selected_branch, story_state, modes_bests, _v7_state())


## v7: crit = progression (charms/allocation) + Ember Fox passive.
func _refresh_crit() -> void:
	logic.set_critical_chance(prog.effective_crit_chance() + CompanionV7.crit_bonus(companion_state))


func _tr(key: String) -> String:
	return I18nV7.tr_key(key, lang)


func _trf(key: String, args: Array) -> String:
	return I18nV7.trf(key, lang, args)


## v4 load: Progression schema (migrates v3 saves). Falls back to a fresh
## hero when no save exists. Stages the opening foe like GameLogic.load_game.
func _load_progress_v4() -> void:
	var data := Progression.load_file()
	if data.is_empty():
		save_loaded = false
		prog = Progression.new(logic.hero)
		story_state = StoryV5.default_state()
		modes_bests = ModesV5.bests_default()
		crafting_state = CraftingV7.default_state()
		companion_state = CompanionV7.default_state()
		achievements_state = AchievementsV7.default_state()
		custom = CustomizationV5.customization_from_hero(logic.hero)
		return
	save_loaded = true
	# v5 blocks (absent in v4 saves -> defaults; lossless v4->v5 migration).
	story_state = StoryV5.normalize_state(data.get("story", {}))
	modes_bests = ModesV5.extract_bests(data)
	crafting_state = CraftingV7.normalize_state(data.get("crafting", {}))
	companion_state = CompanionV7.normalize_state(data.get("companion", {}))
	achievements_state = AchievementsV7.normalize_state(data.get("achievements", {}))
	logic.hero = data.get("hero", logic.hero)
	custom = CustomizationV5.customization_from_hero(logic.hero)
	logic.inventory = data.get("inventory", {})
	logic.quests = data.get("quests", [])
	logic.current_area = String(data.get("current_area", AREA_GLADE))
	logic.bosses_defeated = int(data.get("bosses_defeated", 0))
	logic.story_chapter = int(data.get("story_chapter", 0))
	logic.selected_branch = String(data.get("selected_branch", ""))
	prog = Progression.new(logic.hero)
	prog.apply_state(data.get("progression", {}))
	logic.enemy = GameLogic.next_enemy(int(logic.hero["level"]), logic.current_area)
	logic._reset_battle_fields()
	logic.set("_battle_prepared", true)


## Progression calls the ridge area "peak"; GameLogic uses "ridge".
func _prog_id(logic_id: String) -> String:
	return "peak" if logic_id == AREA_RIDGE else logic_id


func _logic_id(prog_id: String) -> String:
	return AREA_RIDGE if prog_id == "peak" else prog_id


func _prog_state() -> Dictionary:
	return {"current_area": _prog_id(logic.current_area), "unlocked_areas": prog.state_dict().get("unlocked_areas", []), "bosses_cleared": prog.state_dict().get("bosses_cleared", {}), "unspent_points": prog.unspent_points, "hero": logic.hero, "progression": prog.state_dict()}


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back()
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if battle_started and logic and not logic.battle_over() and not get_tree().paused:
			_show_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_handle_back()
		return
	# v7: keyboard shortcuts (gamepad uses focus navigation + ui_accept).
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if battle_started and not buttons_locked and not busy and logic and not logic.battle_over():
			var key_map := {KEY_1: "attack", KEY_2: "quick", KEY_3: "fireburst", KEY_4: "evade", KEY_5: "defend", KEY_6: "potion", KEY_P: "potion"}
			var kc := (event as InputEventKey).keycode
			if key_map.has(kc):
				_on_action(String(key_map[kc]))
			elif kc == KEY_E:
				_use_elixir()
			elif kc == KEY_G:
				_use_greater_potion()


func _handle_back() -> void:
	var flags := {
		"pause_open": pause_menu != null and is_instance_valid(pause_menu) and pause_menu.visible,
		"settings_open": settings_panel != null and is_instance_valid(settings_panel) and settings_panel.visible,
		"shop_open": shop_screen != null and is_instance_valid(shop_screen) and shop_screen.visible,
		"map_open": map_screen != null and is_instance_valid(map_screen) and map_screen.visible,
		"story_open": (story_panel != null and is_instance_valid(story_panel) and story_panel.visible) or (ending_panel != null and is_instance_valid(ending_panel) and ending_panel.visible),
		"hero_open": hero_screen != null and is_instance_valid(hero_screen) and hero_screen.visible,
		"result_open": result_panel != null and is_instance_valid(result_panel) and result_panel.visible,
		"quest_open": quest_panel != null and is_instance_valid(quest_panel) and quest_panel.visible,
		"modes_open": modes_panel != null and is_instance_valid(modes_panel) and modes_panel.visible,
		"custom_open": custom_panel != null and is_instance_valid(custom_panel) and custom_panel.visible,
		"levelup_open": levelup_panel != null and is_instance_valid(levelup_panel) and levelup_panel.visible,
		"tutorial_open": tutorial != null and tutorial.active,
		"in_battle": battle_started and not logic.battle_over(),
		"title_open": title_panel != null and is_instance_valid(title_panel),
	}
	var ctx := PolishV5.context_from_visibility(flags)
	match PolishV5.back_action(ctx):
		PolishV5.ACTION_OPEN_PAUSE:
			_show_pause()
		PolishV5.ACTION_CLOSE_PANEL:
			_sfx("ui_back", -5.0)
			if flags["settings_open"]:
				settings_panel.visible = false
			elif flags["pause_open"]:
				pause_menu.close()
			elif flags["tutorial_open"]:
				_skip_tutorial()
			elif flags["story_open"]:
				_skip_story()
			elif flags["quest_open"]:
				_close_v5_panel(quest_panel)
			elif flags["modes_open"]:
				_close_v5_panel(modes_panel)
			else:
				_hide_screens()
		PolishV5.ACTION_GO_TITLE:
			if result_panel:
				result_panel.visible = false
			_exit_mode()
			_show_title()
		_:
			# v6: title root — confirm-before-quit if enabled, else stay.
			if confirm_quit and ctx == "title":
				_show_quit_confirm()

# ---------------------------------------------------------------- audio (v3)
var sfx3d_players: Array[AudioStreamPlayer3D] = []
var music_player_b: AudioStreamPlayer
var music_active_b := false
var music_base_db := -13.0
var music_vol := 0.8
var sfx_vol := 0.9

func _build_audio() -> void:
	# Buses: Music + SFX under Master (sliders on title).
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	_apply_bus_volumes()
	for name in AUDIO_FILES:
		var p: String = AUDIO_FILES[name]
		if ResourceLoader.exists(p):
			audio_streams[name] = load(p)
		elif ResourceLoader.exists(p.replace(".ogg", ".wav")):
			audio_streams[name] = load(p.replace(".ogg", ".wav"))
	for i in 10:
		var pl := AudioStreamPlayer.new()
		pl.bus = "SFX"
		add_child(pl)
		sfx_players.append(pl)
	for i in 8:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 6.0
		p3.max_distance = 40.0
		p3.panning_strength = 1.0
		add_child(p3)
		sfx3d_players.append(p3)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	music_player_b = AudioStreamPlayer.new()
	music_player_b.bus = "Music"
	add_child(music_player_b)
	ambient_player = AudioStreamPlayer.new()
	ambient_player.bus = "Music"
	add_child(ambient_player)
	for key in ["music_battle", "music_title", "music_cavern", "music_frost", "music_peak", "music_citadel", "music_boss", "music_map", "ambient_forest", "ambient_cavern"]:
		var s: Variant = audio_streams.get(key)
		if s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		elif s is AudioStream:
			# OggVorbis loop API varies by version; set whichever exists.
			var props: Array[String] = []
			for pr in s.get_property_list():
				props.append(String(pr["name"]))
			if props.has("loop_mode"):
				s.set("loop_mode", 1)
			elif props.has("loop"):
				s.set("loop", true)


func _apply_bus_volumes() -> void:
	var mi := AudioServer.get_bus_index("Music")
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(music_vol, 0.001)))
	var si := AudioServer.get_bus_index("SFX")
	if si >= 0:
		AudioServer.set_bus_volume_db(si, linear_to_db(maxf(sfx_vol, 0.001)))


func _sfx(sfx_name: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	var stream: Variant = audio_streams.get(sfx_name)
	if stream == null:
		return
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = stream
			pl.volume_db = vol_db
			pl.pitch_scale = pitch * rng.randf_range(0.95, 1.05)
			pl.play()
			return


## Positional SFX: hero-side sounds pan left, enemy-side right (camera listener).
func _sfx_at(sfx_name: String, pos: Vector3, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	var stream: Variant = audio_streams.get(sfx_name)
	if stream == null:
		_sfx(sfx_name, vol_db, pitch)
		return
	for p3 in sfx3d_players:
		if not p3.playing:
			p3.global_position = pos
			p3.stream = stream
			p3.volume_db = vol_db
			p3.pitch_scale = pitch * rng.randf_range(0.95, 1.05)
			p3.play()
			return
	_sfx(sfx_name, vol_db, pitch)


func _play_music(track: String, vol_db: float = -13.0) -> void:
	# v5: MusicV5 owns crossfades (per-area variants + boss + map).
	# Legacy battle.gd keys ("music_battle"...) translate to MusicV5 keys.
	if music_v5:
		var key_map := {"music_battle": "glade", "music_cavern": "cavern", "music_title": "title", "music_frost": "frost", "music_peak": "peak", "music_citadel": "citadel", "music_boss": "boss", "music_map": "map"}
		music_v5.crossfade_to(String(key_map.get(track, track)), 1.0, vol_db)
		return
	var stream: Variant = audio_streams.get(track)
	if stream == null:
		if track == "music_cavern":
			stream = audio_streams.get("music_battle")
		elif track == "music_title":
			stream = audio_streams.get("music_battle")
		if stream == null:
			return
	var cur := music_player_b if music_active_b else music_player
	if cur.stream == stream and cur.playing:
		return
	music_base_db = vol_db
	var nxt := music_player if music_active_b else music_player_b
	nxt.stream = stream
	nxt.volume_db = -40.0
	nxt.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(nxt, "volume_db", vol_db, 1.0)
	if cur.playing:
		tw.tween_property(cur, "volume_db", -40.0, 1.0)
		tw.chain().tween_callback(cur.stop)
	music_active_b = not music_active_b


func _duck_music_for_jingle() -> void:
	if music_v5:
		music_v5.duck_for_jingle()
		return
	var cur := music_player_b if music_active_b else music_player
	if not cur.playing:
		return
	var tw := create_tween()
	tw.tween_property(cur, "volume_db", music_base_db - 12.0, 0.15)
	tw.tween_interval(1.6)
	tw.tween_property(cur, "volume_db", music_base_db, 0.6)


func _play_ambient(area: String) -> void:
	var key := "ambient_cavern" if area == AREA_CAVES else "ambient_forest"
	var stream: Variant = audio_streams.get(key)
	if stream == null:
		return
	if ambient_player.stream == stream and ambient_player.playing:
		return
	ambient_player.stream = stream
	ambient_player.volume_db = -16.0
	ambient_player.play()


func _set_muted(on: bool) -> void:
	muted = on
	AudioServer.set_bus_mute(0, muted)
	_save_settings()


func _show_pause() -> void:
	# v5: full pause menu (Resume / Settings / Quit to Map).
	if pause_menu == null or not is_instance_valid(pause_menu):
		pause_menu = PolishV5.build_pause_menu(ui_layer, {
			"resume": func() -> void: _sfx("click", -5.0),
			"settings": func() -> void: _show_settings(),
			"quit_to_map": func() -> void: _quit_to_map(),
		})
		a11y.apply_to_control_tree(pause_menu)
	pause_menu.open()


func _quit_to_map() -> void:
	_exit_mode()
	_save_progress()
	battle_started = false
	if result_panel:
		result_panel.visible = false
	_set_buttons_enabled(false)
	_show_map()


func _process(delta: float) -> void:
	elapsed += delta
	# v7: Ember Fox idle hop beside the hero.
	if companion_node and is_instance_valid(companion_node):
		_fox_hop_t += delta
		companion_node.position.y = absf(sin(_fox_hop_t * 3.2)) * 0.07
	# v6: hold-to-preview + auto-battle.
	if _hold_key != "":
		_hold_t += delta
		if _hold_t >= 0.35:
			_show_preview(_hold_key)
			_hold_key = ""
	if auto_battle and battle_started and not busy and not buttons_locked and logic and not logic.battle_over() and not get_tree().paused and not (tutorial and tutorial.active) and not (result_panel and is_instance_valid(result_panel) and result_panel.visible):
		_auto_acc += delta
		if _auto_acc >= 0.7:
			_auto_acc = 0.0
			_on_action(UxV6.auto_action(logic.hero_hp(), logic.hero_max_hp(), logic.hero_potions(), logic.can_use_fireburst()))
	if camera:
		var t := elapsed
		var shake := Vector3.ZERO
		if shake_amp > 0.001:
			var sa := shake_amp * (a11y.shake_scale() if a11y else 1.0)
			shake = Vector3(randf_range(-sa, sa), randf_range(-sa, sa), 0.0)
			shake_amp = move_toward(shake_amp, 0.0, delta * 0.55)
		camera.position = cam_base_pos + Vector3(sin(t * 0.22) * 0.1, sin(t * 0.33) * 0.045, 0.0) + shake
		camera.look_at(cam_look, Vector3.UP)
	# Wolf tail/ear micro-motion.
	if wolf_skel and is_instance_valid(wolf_skel):
		for i in wolf_tail_bones.size():
			var idx := wolf_tail_bones[i]
			var rest := wolf_skel.get_bone_rest(idx)
			var q := Quaternion(Vector3.RIGHT, sin(elapsed * 2.6 + float(i) * 0.7) * 0.16)
			wolf_skel.set_bone_pose_rotation(idx, rest.basis.get_rotation_quaternion() * q)
	# Cape secondary lag + weapon sway.
	if hero_cape and is_instance_valid(hero_cape):
		hero_cape.rotation.x = sin(elapsed * 1.4 - 0.6) * 0.07
	if hero_sword and is_instance_valid(hero_sword):
		hero_sword.rotation.z = sin(elapsed * 1.15) * 0.045
	if hero_plume and is_instance_valid(hero_plume):
		hero_plume.rotation.z = sin(elapsed * 1.9 - 0.4) * 0.12
	if hero_cape_cloth and is_instance_valid(hero_cape_cloth):
		hero_cape_cloth.rotation.x = deg_to_rad(14.0) + sin(elapsed * 1.4 - 0.9) * 0.09
	# Warden orb/core pulse.
	if warden_orb and is_instance_valid(warden_orb):
		var ps := 1.0 + sin(elapsed * 3.1) * 0.16
		warden_orb.scale = Vector3.ONE * ps
	if warden_core and is_instance_valid(warden_core):
		var cs := 1.0 + sin(elapsed * 2.3 + 1.0) * 0.12
		warden_core.scale = Vector3.ONE * cs
	# Cavern lava light flicker.
	for i in lava_lights.size():
		var ll := lava_lights[i]
		if is_instance_valid(ll):
			ll.light_energy = 1.15 + sin(elapsed * 5.3 + float(i) * 2.1) * 0.22 + sin(elapsed * 11.7 + float(i)) * 0.08
	# v4 Citadel floating shards bob.
	for sh in _v4_shards:
		if is_instance_valid(sh):
			sh.position.y = float(sh.get_meta("base_y", sh.position.y)) + sin(elapsed * 0.9 + float(sh.get_meta("phase", 0.0))) * 0.14
			sh.rotation.y += delta * 0.35
	# v4 Frost aurora pulse.
	for i in _v4_aurora.size():
		var band = _v4_aurora[i]
		if is_instance_valid(band):
			var bm := band.material_override as StandardMaterial3D
			if bm:
				bm.albedo_color.a = 0.16 + 0.1 * (0.5 + 0.5 * sin(elapsed * 0.45 + float(i) * 1.3))
	# Blob shadows tighten/shrink as characters rise.
	_update_blob(hero_node, hero_blob)
	_update_blob(enemy_node, enemy_blob)
	if warden_rune and is_instance_valid(warden_rune):
		warden_rune.rotation.y += delta * 0.9
	# Low-HP heartbeat vignette (v5: PolishV5 pulse + heartbeat sound).
	if vignette and logic:
		var frac := float(logic.hero_hp()) / maxf(1.0, float(logic.hero_max_hp()))
		var st := PolishV5.low_hp_state(frac)
		if bool(st.get("active", false)) and not logic.battle_over() and battle_started:
			vignette.modulate.a = PolishV5.pulse_alpha(frac, elapsed, a11y.reduce_flash if a11y else false)
			_heartbeat_acc += delta
			var interval := PolishV5.heartbeat_interval(frac)
			if interval > 0.0 and _heartbeat_acc >= interval:
				_heartbeat_acc = 0.0
				_sfx(PolishV5.HEARTBEAT_SFX, PolishV5.heartbeat_volume_db(frac), PolishV5.HEARTBEAT_PITCH)
		else:
			vignette.modulate.a = 0.0
			_heartbeat_acc = 0.0
	# v5: boss-rush timer HUD.
	if active_mode == "boss_rush" and mode_hud and mode_hud.visible:
		_refresh_mode_hud()

func _update_blob(node: Node3D, blob: MeshInstance3D) -> void:
	if node == null or blob == null or not is_instance_valid(blob):
		return
	var lift := clampf(node.position.y, 0.0, 1.2)
	var s := 1.0 - lift * 0.28
	blob.scale = Vector3(s, 1.0, s)
	var m := blob.material_override as StandardMaterial3D
	if m:
		m.albedo_color.a = 0.4 - lift * 0.18

# ---------------------------------------------------------------- environment
func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.03, 0.025)
	sky_mat.sky_horizon_color = Color(0.07, 0.13, 0.09)
	sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.015)
	sky_mat.ground_horizon_color = Color(0.06, 0.11, 0.07)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.42, 0.38)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.1, 0.07)
	env.fog_density = 0.014
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.88, 0.7)
	sun_light.light_energy = 1.55
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.6
	sun_light.directional_shadow_max_distance = 22.0
	sun_light.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	add_child(sun_light)

	rim_light = SpotLight3D.new()
	rim_light.light_color = Color(0.5, 0.78, 1.0)
	rim_light.light_energy = 3.4
	rim_light.spot_range = 20.0
	rim_light.spot_angle = 42.0
	rim_light.position = Vector3(0.0, 4.8, -6.5)
	add_child(rim_light)
	rim_light.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	var warm_fill := OmniLight3D.new()
	warm_fill.light_color = Color(1.0, 0.62, 0.32)
	warm_fill.light_energy = 0.55
	warm_fill.omni_range = 9.0
	warm_fill.position = Vector3(-3.5, 2.0, 3.2)
	add_child(warm_fill)

	camera = Camera3D.new()
	camera.position = cam_base_pos
	camera.fov = 48.0
	add_child(camera)
	camera.look_at(cam_look, Vector3.UP)

# ---------------------------------------------------------------- stage
func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _place_prop(fname: String, pos: Vector3, target_h: float, dark: float = 1.0) -> void:
	var scene: PackedScene = load("res://assets/props/" + fname)
	if scene == null:
		return
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = rng.randf_range(0.0, TAU)
	stage_root.add_child(inst)
	var h := _node_height(inst)
	if h > 0.01:
		inst.scale = Vector3.ONE * (target_h / h)
	if dark < 1.0:
		_tint_all(inst, Color(dark, dark, dark))

func _tint_all(root: Node, mult: Color) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				for i in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
					if m:
						var dup := m.duplicate() as StandardMaterial3D
						dup.albedo_color = dup.albedo_color * mult
						mi.set_surface_override_material(i, dup)
		for c in cur.get_children():
			stack.append(c)

func _build_stage_glade() -> void:
	var ground := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 8.5
	cyl.bottom_radius = 9.4
	cyl.height = 0.5
	cyl.radial_segments = 40
	ground.mesh = cyl
	ground.material_override = _mat(Color(0.045, 0.105, 0.06))
	ground.position = Vector3(0.0, -0.25, 0.0)
	stage_root.add_child(ground)

	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 3.4
	disc_mesh.bottom_radius = 3.4
	disc_mesh.height = 0.06
	disc_mesh.radial_segments = 40
	disc.mesh = disc_mesh
	disc.material_override = _mat(Color(0.07, 0.155, 0.085))
	disc.position = Vector3(0.0, 0.03, 0.0)
	stage_root.add_child(disc)

	# Ground texture variation: flattened patches in varied dark greens.
	var patch_colors := [Color(0.06, 0.13, 0.07), Color(0.09, 0.16, 0.08), Color(0.05, 0.11, 0.06), Color(0.1, 0.15, 0.07)]
	for i in 14:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r := rng.randf_range(0.5, 1.3)
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		cm.radial_segments = 18
		p.mesh = cm
		p.material_override = _mat(patch_colors[i % patch_colors.size()])
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(1.2, 6.8)
		p.position = Vector3(cos(ang) * rad, 0.012, sin(ang) * rad * 0.7 - 0.6)
		stage_root.add_child(p)

	# Far silhouette tree line (dark, value-separated backdrop).
	var far_trees := ["tree_tall_dark.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_tall_dark.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_tall_dark.glb", "tree_default_dark.glb", "tree_tall_dark.glb"]
	for i in far_trees.size():
		var x := -9.0 + float(i) * 1.8
		_place_prop(far_trees[i], Vector3(x, 0.0, -9.5 - float(i % 3) * 0.9), 5.2 + float(i % 4) * 0.7, 0.35)

	# Midground trees, varied scale/rotation.
	var trees := ["tree_oak.glb", "tree_oak_dark.glb", "tree_pineRoundC.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_pineRoundC.glb", "tree_oak.glb", "tree_tall_dark.glb"]
	for i in trees.size():
		var ang := -2.3 + float(i) * 0.57
		var rad := 6.2 + float(i % 3) * 0.8
		_place_prop(trees[i], Vector3(sin(ang) * rad, 0.0, -abs(cos(ang)) * rad - 1.4), 3.4 + float(i % 4) * 0.6, 0.8)

	# Scatter: rocks, stump, mushrooms, bushes, flowers.
	var scatter := {
		"stone_largeA.glb": [Vector3(-3.6, 0, -2.2), 1.1], "rock_largeB.glb": [Vector3(3.9, 0, -2.6), 1.3],
		"rock_smallA.glb": [Vector3(2.8, 0, 1.8), 0.5], "stump_old.glb": [Vector3(-4.2, 0, 0.6), 0.7],
		"log.glb": [Vector3(4.4, 0, 0.9), 0.6], "mushroom_redGroup.glb": [Vector3(-2.9, 0, -3.1), 0.55],
		"plant_bush.glb": [Vector3(-3.2, 0, 2.4), 0.9], "plant_bushSmall.glb": [Vector3(3.3, 0, 2.8), 0.6],
		"grass_large.glb": [Vector3(-1.2, 0, -3.4), 0.8], "grass.glb": [Vector3(1.4, 0, -3.6), 0.6],
		"flower_purpleA.glb": [Vector3(0.2, 0, -3.2), 0.45],
	}
	for fname in scatter:
		var spec: Array = scatter[fname]
		_place_prop(fname, spec[0], float(spec[1]))

	# Extra flowers + mushrooms sprinkled on the disc edge.
	for i in 8:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.6, 3.3)
		var f := "flower_purpleA.glb" if i % 2 == 0 else "mushroom_redGroup.glb"
		_place_prop(f, Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.75), rng.randf_range(0.3, 0.5))

	# Foreground framing: grass tufts + rocks at frame corners.
	_place_prop("grass_large.glb", Vector3(-3.9, 0, 3.4), 1.1)
	_place_prop("grass_large.glb", Vector3(4.1, 0, 3.2), 1.0)
	_place_prop("grass.glb", Vector3(-3.1, 0, 3.9), 0.7)
	_place_prop("grass.glb", Vector3(3.2, 0, 4.0), 0.65)
	_place_prop("rock_smallA.glb", Vector3(-4.5, 0, 2.6), 0.7)
	_place_prop("rock_smallA.glb", Vector3(4.6, 0, 2.4), 0.6)

	# Light shafts: cheap transparent cones.
	for i in 3:
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 1.15
		cm.height = 7.0
		cm.radial_segments = 12
		shaft.mesh = cm
		shaft.material_override = _unshaded(Color(1.0, 0.9, 0.6, 0.045))
		shaft.position = Vector3(-2.6 + float(i) * 2.6, 3.4, -3.4)
		shaft.rotation.z = deg_to_rad(14.0)
		stage_root.add_child(shaft)

	# Worn dirt patch center stage.
	var dirt := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 2.1
	dm.bottom_radius = 2.3
	dm.height = 0.025
	dm.radial_segments = 26
	dirt.mesh = dm
	dirt.material_override = _mat(Color(0.16, 0.12, 0.07))
	dirt.position = Vector3(0.0, 0.055, 0.1)
	dirt.scale = Vector3(1.25, 1.0, 0.8)
	stage_root.add_child(dirt)
	# Pebbles.
	for i in 7:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.2, 5.6)
		_place_prop("rock_smallA.glb", Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.7), rng.randf_range(0.18, 0.34))
	# Distant hills.
	for i in 3:
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 5.5 - float(i) * 0.8
		hm.height = (5.5 - float(i) * 0.8) * 2.0
		hill.mesh = hm
		hill.material_override = _mat(Color(0.03, 0.07, 0.045))
		hill.position = Vector3(-7.0 + float(i) * 7.0, -2.6, -15.0)
		hill.scale = Vector3(1.3, 0.55, 1.0)
		stage_root.add_child(hill)
	# Moon.
	var moon := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.85
	mm.height = 1.7
	moon.mesh = mm
	moon.material_override = _unshaded(Color(0.92, 0.95, 0.88))
	moon.position = Vector3(5.5, 7.5, -16.0)
	stage_root.add_child(moon)
	# Stars (static particle field).
	var stars := GPUParticles3D.new()
	stars.amount = 90
	stars.lifetime = 30.0
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3.ZERO
	spm.initial_velocity_min = 0.0
	spm.initial_velocity_max = 0.0
	spm.gravity = Vector3.ZERO
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(11.0, 3.5, 0.5)
	spm.scale_min = 0.6
	spm.scale_max = 1.3
	stars.process_material = spm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.05, 0.05)
	var sqm := _unshaded(Color(0.9, 0.95, 1.0, 0.8))
	sqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = sqm
	stars.draw_pass_1 = sq
	stars.position = Vector3(0.0, 7.0, -15.5)
	stage_root.add_child(stars)
	# Ground mist layers.
	for i in 2:
		var mist := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(13.0, 7.0)
		mist.mesh = pm2
		mist.material_override = _unshaded(Color(0.75, 0.85, 0.78, 0.05 + float(i) * 0.02))
		mist.position = Vector3(0.0, 0.22 + float(i) * 0.3, -1.5)
		stage_root.add_child(mist)
	# Falling leaves.
	var leaves := GPUParticles3D.new()
	leaves.amount = 22
	leaves.lifetime = 7.0
	var lpm := ParticleProcessMaterial.new()
	lpm.direction = Vector3(0.25, -1, 0)
	lpm.spread = 18.0
	lpm.initial_velocity_min = 0.35
	lpm.initial_velocity_max = 0.7
	lpm.gravity = Vector3(0, -0.25, 0)
	lpm.orbit_velocity_min = 0.15
	lpm.orbit_velocity_max = 0.4
	lpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lpm.emission_box_extents = Vector3(5.0, 0.4, 3.0)
	lpm.scale_min = 0.7
	lpm.scale_max = 1.2
	leaves.process_material = lpm
	var lq := QuadMesh.new()
	lq.size = Vector2(0.09, 0.07)
	var lqm := _unshaded(Color(0.45, 0.62, 0.25, 0.85))
	lqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lq.material = lqm
	leaves.draw_pass_1 = lq
	leaves.position = Vector3(0.0, 4.6, -0.8)
	stage_root.add_child(leaves)
	# Stage pool of light.
	var pool := SpotLight3D.new()
	pool.light_color = Color(1.0, 0.9, 0.72)
	pool.light_energy = 1.15
	pool.spot_range = 14.0
	pool.spot_angle = 34.0
	pool.position = Vector3(0.0, 7.5, 1.2)
	stage_root.add_child(pool)
	pool.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)

	# Fireflies with varied motion.
	var motes := GPUParticles3D.new()
	motes.amount = 48
	motes.lifetime = 6.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.06
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3.ZERO
	pm.orbit_velocity_min = 0.05
	pm.orbit_velocity_max = 0.22
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.5, 1.6, 3.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(1.0, 0.85, 0.4, 0.55)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	motes.draw_pass_1 = quad
	motes.position = Vector3(0.0, 1.4, -0.5)
	stage_root.add_child(motes)

# ---------------------------------------------------------------- areas (v3+v4)
## Stage variants: logic area ids ("glade", "caves", "frost", "ridge",
## "citadel") plus "glade_night" (palette swap of the Glade).
func _logic_area_for_variant(variant: String) -> String:
	if variant == "glade_night":
		return AREA_GLADE
	return variant if AREA_ORDER.has(variant) else AREA_GLADE


func _build_stage_for_area(variant: String) -> void:
	stage_area = variant
	lava_lights.clear()
	_v4_shards = []
	_v4_aurora = []
	_v4_stage_env = {}
	if stage_root:
		for c in stage_root.get_children():
			c.queue_free()
	if variant in [AREA_FROST, AREA_RIDGE, AREA_CITADEL]:
		var stage := AreasV4.build_for_area(variant, rng)
		if not stage.is_empty():
			_v4_stage_env = stage
			stage_root.add_child(stage["root"])
			for ll in stage.get("lava_lights", []):
				lava_lights.append(ll)
			_v4_shards = stage.get("floating_shards", [])
			_v4_aurora = stage.get("aurora_bands", [])
	elif variant in ["harbor", "library", "summit"]:
		# v7 Chapter 2 sets (AreasCh2V7 mirrors the AreasV4 dict contract).
		var stage2: Dictionary = AreasCh2V7.build_for_area(variant, stage_root, rng)
		if not stage2.is_empty():
			_v4_stage_env = stage2
			if stage2.has("root") and (stage2["root"] as Node).get_parent() == null:
				stage_root.add_child(stage2["root"])
			for ll in stage2.get("lava_lights", []):
				lava_lights.append(ll)
			_v4_shards = stage2.get("floating_shards", [])
			_v4_aurora = stage2.get("aurora_bands", [])
	_apply_area_environment(variant)
	if variant == AREA_CAVES:
		_build_stage_cavern()
	elif variant in [AREA_FROST, AREA_RIDGE, AREA_CITADEL, "harbor", "library", "summit"]:
		pass # AreasV4/AreasCh2V7 root already added above
	else:
		_build_stage_glade()
		if variant == "glade_night":
			_apply_night_overlay()
	_play_ambient(_logic_area_for_variant(variant))


func _apply_area_environment(variant: String) -> void:
	if world_env == null:
		return
	var env := world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	if not _v4_stage_env.is_empty():
		# v4 areas: environment values come from AreasV4 (key-for-key mirror).
		sky_mat.sky_top_color = _v4_stage_env.get("sky_top_color", sky_mat.sky_top_color)
		sky_mat.sky_horizon_color = _v4_stage_env.get("sky_horizon_color", sky_mat.sky_horizon_color)
		sky_mat.ground_bottom_color = _v4_stage_env.get("ground_bottom_color", sky_mat.ground_bottom_color)
		sky_mat.ground_horizon_color = _v4_stage_env.get("ground_horizon_color", sky_mat.ground_horizon_color)
		env.ambient_light_color = _v4_stage_env.get("ambient_color", env.ambient_light_color)
		env.ambient_light_energy = float(_v4_stage_env.get("ambient_energy", env.ambient_light_energy))
		env.fog_light_color = _v4_stage_env.get("fog_color", env.fog_light_color)
		env.fog_density = float(_v4_stage_env.get("fog_density", env.fog_density))
		sun_light.light_color = _v4_stage_env.get("sun_color", sun_light.light_color)
		sun_light.light_energy = float(_v4_stage_env.get("sun_energy", sun_light.light_energy))
		rim_light.light_color = _v4_stage_env.get("rim_color", rim_light.light_color)
		rim_light.light_energy = float(_v4_stage_env.get("rim_energy", rim_light.light_energy))
		return
	match variant:
		"harbor":
			sky_mat.sky_top_color = Color(0.01, 0.05, 0.09)
			sky_mat.sky_horizon_color = Color(0.05, 0.16, 0.2)
			sky_mat.ground_bottom_color = Color(0.005, 0.03, 0.05)
			sky_mat.ground_horizon_color = Color(0.04, 0.12, 0.14)
			env.ambient_light_color = Color(0.3, 0.5, 0.55)
			env.ambient_light_energy = 0.5
			env.fog_light_color = Color(0.06, 0.16, 0.18)
			env.fog_density = 0.02
			sun_light.light_color = Color(0.8, 0.95, 1.0)
			sun_light.light_energy = 1.1
			rim_light.light_color = Color(0.4, 0.9, 0.95)
			rim_light.light_energy = 3.2
		"library":
			sky_mat.sky_top_color = Color(0.03, 0.015, 0.005)
			sky_mat.sky_horizon_color = Color(0.1, 0.05, 0.015)
			sky_mat.ground_bottom_color = Color(0.02, 0.01, 0.005)
			sky_mat.ground_horizon_color = Color(0.08, 0.04, 0.01)
			env.ambient_light_color = Color(0.55, 0.4, 0.25)
			env.ambient_light_energy = 0.5
			env.fog_light_color = Color(0.09, 0.05, 0.02)
			env.fog_density = 0.016
			sun_light.light_color = Color(1.0, 0.8, 0.55)
			sun_light.light_energy = 1.2
			rim_light.light_color = Color(1.0, 0.7, 0.35)
			rim_light.light_energy = 3.0
		"summit":
			sky_mat.sky_top_color = Color(0.004, 0.008, 0.04)
			sky_mat.sky_horizon_color = Color(0.04, 0.07, 0.16)
			sky_mat.ground_bottom_color = Color(0.005, 0.008, 0.02)
			sky_mat.ground_horizon_color = Color(0.03, 0.05, 0.1)
			env.ambient_light_color = Color(0.35, 0.45, 0.7)
			env.ambient_light_energy = 0.5
			env.fog_light_color = Color(0.04, 0.07, 0.14)
			env.fog_density = 0.012
			sun_light.light_color = Color(0.85, 0.9, 1.0)
			sun_light.light_energy = 1.3
			rim_light.light_color = Color(0.6, 0.8, 1.0)
			rim_light.light_energy = 3.8
		AREA_CAVES:
			sky_mat.sky_top_color = Color(0.008, 0.006, 0.01)
			sky_mat.sky_horizon_color = Color(0.05, 0.03, 0.02)
			sky_mat.ground_bottom_color = Color(0.005, 0.004, 0.005)
			sky_mat.ground_horizon_color = Color(0.04, 0.025, 0.02)
			env.ambient_light_color = Color(0.32, 0.24, 0.2)
			env.ambient_light_energy = 0.38
			env.fog_light_color = Color(0.05, 0.03, 0.02)
			env.fog_density = 0.028
			sun_light.light_color = Color(1.0, 0.82, 0.62)
			sun_light.light_energy = 0.5
			rim_light.light_color = Color(1.0, 0.52, 0.22)
			rim_light.light_energy = 2.1
		"glade_night":
			sky_mat.sky_top_color = Color(0.004, 0.008, 0.03)
			sky_mat.sky_horizon_color = Color(0.03, 0.05, 0.11)
			sky_mat.ground_bottom_color = Color(0.004, 0.006, 0.015)
			sky_mat.ground_horizon_color = Color(0.025, 0.04, 0.09)
			env.ambient_light_color = Color(0.24, 0.32, 0.5)
			env.ambient_light_energy = 0.42
			env.fog_light_color = Color(0.03, 0.05, 0.1)
			env.fog_density = 0.02
			sun_light.light_color = Color(0.68, 0.78, 1.0)
			sun_light.light_energy = 0.95
			rim_light.light_color = Color(0.55, 0.8, 1.0)
			rim_light.light_energy = 4.4
		_:
			sky_mat.sky_top_color = Color(0.015, 0.03, 0.025)
			sky_mat.sky_horizon_color = Color(0.07, 0.13, 0.09)
			sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.015)
			sky_mat.ground_horizon_color = Color(0.06, 0.11, 0.07)
			env.ambient_light_color = Color(0.32, 0.42, 0.38)
			env.ambient_light_energy = 0.5
			env.fog_light_color = Color(0.05, 0.1, 0.07)
			env.fog_density = 0.014
			sun_light.light_color = Color(1.0, 0.88, 0.7)
			sun_light.light_energy = 1.55
			rim_light.light_color = Color(0.5, 0.78, 1.0)
			rim_light.light_energy = 3.4


func _apply_night_overlay() -> void:
	# Extra fireflies + a cool moon shaft for the night palette swap.
	var motes := GPUParticles3D.new()
	motes.amount = 70
	motes.lifetime = 7.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3.ZERO
	pm.orbit_velocity_min = 0.06
	pm.orbit_velocity_max = 0.25
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(5.0, 1.8, 3.2)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.045, 0.045)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(0.75, 0.95, 0.55, 0.8)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	motes.draw_pass_1 = quad
	motes.position = Vector3(0.0, 1.2, -0.5)
	stage_root.add_child(motes)
	var moonbeam := SpotLight3D.new()
	moonbeam.light_color = Color(0.65, 0.8, 1.0)
	moonbeam.light_energy = 1.3
	moonbeam.spot_range = 16.0
	moonbeam.spot_angle = 30.0
	moonbeam.position = Vector3(3.5, 8.0, -2.0)
	stage_root.add_child(moonbeam)
	moonbeam.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)


func _build_stage_cavern() -> void:
	var ground := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 8.5
	cyl.bottom_radius = 9.4
	cyl.height = 0.5
	cyl.radial_segments = 40
	ground.mesh = cyl
	ground.material_override = _mat(Color(0.055, 0.052, 0.068), 1.0)
	ground.position = Vector3(0.0, -0.25, 0.0)
	stage_root.add_child(ground)
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 3.4
	disc_mesh.bottom_radius = 3.4
	disc_mesh.height = 0.06
	disc_mesh.radial_segments = 40
	disc.mesh = disc_mesh
	disc.material_override = _mat(Color(0.085, 0.08, 0.1), 0.95)
	disc.position = Vector3(0.0, 0.03, 0.0)
	stage_root.add_child(disc)
	# Rock patches.
	for i in 12:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r := rng.randf_range(0.5, 1.4)
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		cm.radial_segments = 14
		p.mesh = cm
		p.material_override = _mat(Color(0.09 + float(i % 3) * 0.015, 0.085, 0.1), 1.0)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(1.4, 6.8)
		p.position = Vector3(cos(ang) * rad, 0.012, sin(ang) * rad * 0.7 - 0.6)
		stage_root.add_child(p)
	# Glowing lava cracks radiating from center stage.
	for i in 5:
		var crack := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(1.2, 2.2), 0.015, 0.07)
		crack.mesh = bm
		var cmat := _mat(Color(0.5, 0.15, 0.02), 0.6)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.38, 0.05)
		cmat.emission_energy_multiplier = 2.4
		crack.material_override = cmat
		var ang := rng.randf_range(0.0, TAU)
		crack.position = Vector3(cos(ang) * 2.6, 0.045, sin(ang) * 1.9)
		crack.rotation.y = -ang
		stage_root.add_child(crack)
	# Lava pools with flickering lights.
	var pool_spots := [Vector3(-3.9, 0.02, -2.1), Vector3(4.3, 0.02, -2.3), Vector3(-1.6, 0.02, -4.4)]
	for spot in pool_spots:
		var pool := MeshInstance3D.new()
		var pm2 := CylinderMesh.new()
		pm2.top_radius = rng.randf_range(0.9, 1.3)
		pm2.bottom_radius = pm2.top_radius
		pm2.height = 0.04
		pm2.radial_segments = 20
		pool.mesh = pm2
		var pmat := _mat(Color(0.55, 0.16, 0.02), 0.4)
		pmat.emission_enabled = true
		pmat.emission = Color(1.0, 0.4, 0.06)
		pmat.emission_energy_multiplier = 2.8
		pool.material_override = pmat
		pool.position = spot
		stage_root.add_child(pool)
		var ll := OmniLight3D.new()
		ll.light_color = Color(1.0, 0.45, 0.12)
		ll.light_energy = 1.15
		ll.omni_range = 5.5
		ll.position = spot + Vector3(0, 0.7, 0)
		stage_root.add_child(ll)
		lava_lights.append(ll)
	# Back wall: ring of big rocks + far silhouettes (kept low/dark so lava
	# pools and crystals stay visible in front of it).
	for i in 11:
		var x := -10.5 + float(i) * 2.1
		_place_prop("rock_largeB.glb", Vector3(x, 0.0, -10.8 - float(i % 3) * 0.9), 3.6 + float(i % 4) * 0.6, 0.32)
	for i in 6:
		var ang := -1.2 + float(i) * 0.48
		_place_prop("stone_largeA.glb", Vector3(sin(ang) * 7.4, 0.0, -abs(cos(ang)) * 7.4 - 1.6), 2.0 + float(i % 3) * 0.5, 0.45)
	# Stalactites (hanging cones) + stalagmites.
	for i in 9:
		var st := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = rng.randf_range(0.3, 0.55)
		sm.bottom_radius = 0.02
		sm.height = rng.randf_range(1.4, 2.6)
		sm.radial_segments = 9
		st.mesh = sm
		st.material_override = _mat(Color(0.1, 0.095, 0.11), 1.0)
		st.position = Vector3(-6.5 + float(i) * 1.6, 5.6 - sm.height * 0.5, -4.5 - float(i % 3) * 1.2)
		stage_root.add_child(st)
	for i in 7:
		var sg := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 0.02
		gm.bottom_radius = rng.randf_range(0.3, 0.5)
		gm.height = rng.randf_range(0.8, 1.8)
		gm.radial_segments = 9
		sg.mesh = gm
		sg.material_override = _mat(Color(0.11, 0.1, 0.12), 1.0)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(3.6, 6.4)
		sg.position = Vector3(cos(ang) * rad, gm.height * 0.5, sin(ang) * rad * 0.7 - 1.0)
		stage_root.add_child(sg)
	# Crystal clusters (emissive shards) with one cyan light.
	var crystal_spots := [Vector3(-2.6, 0, -1.9), Vector3(2.7, 0, -1.8), Vector3(-3.5, 0, 1.2), Vector3(3.6, 0, 1.4)]
	for ci in crystal_spots.size():
		var spot: Vector3 = crystal_spots[ci]
		var col := Color(0.3, 0.85, 1.0) if ci % 2 == 0 else Color(0.72, 0.4, 1.0)
		for j in 4:
			var shard := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.2, rng.randf_range(0.9, 1.7), 0.2)
			shard.mesh = bm
			var smat := _mat(col.darkened(0.4), 0.25)
			smat.emission_enabled = true
			smat.emission = col
			smat.emission_energy_multiplier = 2.4
			shard.material_override = smat
			shard.position = spot + Vector3(rng.randf_range(-0.25, 0.25), bm.size.y * 0.52, rng.randf_range(-0.2, 0.2))
			shard.rotation = Vector3(deg_to_rad(rng.randf_range(-16.0, 16.0)), rng.randf_range(0.0, TAU), deg_to_rad(45.0))
			stage_root.add_child(shard)
		if ci == 0:
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.35, 0.85, 1.0)
			cl.light_energy = 0.8
			cl.omni_range = 4.5
			cl.position = spot + Vector3(0, 0.8, 0)
			stage_root.add_child(cl)
	# Scattered rocks/pebbles, foreground framing.
	_place_prop("rock_smallA.glb", Vector3(-4.2, 0, 3.2), 0.8, 0.7)
	_place_prop("rock_smallA.glb", Vector3(4.3, 0, 3.0), 0.7, 0.7)
	_place_prop("stone_largeA.glb", Vector3(-3.8, 0, -1.8), 1.0, 0.7)
	_place_prop("rock_largeB.glb", Vector3(3.9, 0, -2.0), 1.1, 0.7)
	for i in 6:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.4, 5.4)
		_place_prop("rock_smallA.glb", Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.7), rng.randf_range(0.18, 0.34), 0.8)
	# Rising embers + dust motes.
	var embers := GPUParticles3D.new()
	embers.amount = 40
	embers.lifetime = 3.2
	var epm := ParticleProcessMaterial.new()
	epm.direction = Vector3(0, 1, 0)
	epm.spread = 22.0
	epm.initial_velocity_min = 0.25
	epm.initial_velocity_max = 0.7
	epm.gravity = Vector3.ZERO
	epm.orbit_velocity_min = 0.04
	epm.orbit_velocity_max = 0.14
	epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	epm.emission_box_extents = Vector3(4.5, 0.3, 3.0)
	epm.scale_min = 0.5
	epm.scale_max = 1.1
	embers.process_material = epm
	var eq := QuadMesh.new()
	eq.size = Vector2(0.035, 0.035)
	var eqm := _unshaded(Color(1.0, 0.52, 0.14, 0.8))
	eqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	eq.material = eqm
	embers.draw_pass_1 = eq
	embers.position = Vector3(0.0, 0.3, -0.8)
	stage_root.add_child(embers)
	# Cool shaft from above (cave mouth light).
	var shaft := SpotLight3D.new()
	shaft.light_color = Color(0.75, 0.85, 1.0)
	shaft.light_energy = 1.5
	shaft.spot_range = 18.0
	shaft.spot_angle = 26.0
	shaft.position = Vector3(-2.5, 8.5, 1.0)
	stage_root.add_child(shaft)
	shaft.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)


# ---------------------------------------------------------------- characters
func _node_aabb(n: Node) -> AABB:
	var aabb := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var local: AABB = mi.get_aabb()
			var xf: Transform3D = mi.global_transform if mi.is_inside_tree() else Transform3D.IDENTITY
			var world := xf * local
			if first:
				aabb = world
				first = false
			else:
				aabb = aabb.merge(world)
		for c in cur.get_children():
			stack.append(c)
	return aabb if not first else AABB()

func _node_height(n: Node) -> float:
	return _node_aabb(n).size.y


func _skeleton_span(n: Node) -> float:
	var skel := _find_skeleton(n)
	if skel == null:
		return 0.0
	var lo := INF
	var hi := -INF
	for i in skel.get_bone_count():
		var y := (skel.global_transform * skel.get_bone_global_pose(i)).origin.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return hi - lo if hi > lo else 0.0

func _find_node_named(root: Node, want: String) -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == want:
			return cur
		for c in cur.get_children():
			stack.append(c)
	return null

func _find_skeleton(root: Node) -> Skeleton3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Skeleton3D:
			return cur
		for c in cur.get_children():
			stack.append(c)
	return null

func _bone_attach(inst: Node3D, bone_candidates: Array[String]) -> BoneAttachment3D:
	var skel := _find_skeleton(inst)
	if skel == null:
		return null
	for want in bone_candidates:
		for i in skel.get_bone_count():
			if skel.get_bone_name(i).to_lower() == want.to_lower():
				var att := BoneAttachment3D.new()
				att.bone_name = skel.get_bone_name(i)
				skel.add_child(att)
				return att
	return null

func _each_mesh(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			out.append(cur as MeshInstance3D)
		for c in cur.get_children():
			stack.append(c)
	return out

## Unified material treatment: every character gets the same roughness/specular
## language; per-character palette tweaks come from `tweaks` (material name ->
## dict with optional albedo (multiply), set_albedo, roughness, emission, alpha).
var _rim_shader: Shader

func _rim_material(color: Color, strength: float) -> ShaderMaterial:
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = "shader_type spatial;\nrender_mode blend_add, depth_draw_never, cull_back;\nuniform vec4 rim_color : source_color = vec4(0.5, 0.7, 1.0, 1.0);\nuniform float strength = 0.3;\nvoid fragment() {\n\tfloat f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);\n\tALBEDO = rim_color.rgb * f * strength;\n\tALPHA = f * strength;\n}\n"
	var sm := ShaderMaterial.new()
	sm.shader = _rim_shader
	sm.set_shader_parameter("rim_color", color)
	sm.set_shader_parameter("strength", strength)
	return sm


func _apply_style(inst: Node3D, tweaks: Dictionary, rim_color: Color = Color(0.5, 0.7, 1.0), rim_strength: float = 0.3) -> void:
	for mi in _each_mesh(inst):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			var dup := m.duplicate() as StandardMaterial3D
			dup.roughness = 0.82
			dup.metallic = 0.0
			dup.metallic_specular = 0.35
			dup.next_pass = _rim_material(rim_color, rim_strength)
			var tw: Dictionary = tweaks.get(m.resource_name, {})
			if tw.is_empty():
				tw = tweaks.get("*", {})
			if tw.has("set_albedo"):
				dup.albedo_color = tw["set_albedo"]
			elif tw.has("albedo"):
				dup.albedo_color = dup.albedo_color * (tw["albedo"] as Color)
			if tw.has("roughness"):
				dup.roughness = float(tw["roughness"])
			if tw.has("emission"):
				dup.emission_enabled = true
				dup.emission = tw["emission"]
				dup.emission_energy_multiplier = float(tw.get("emission_energy", 1.2))
			if tw.has("alpha"):
				dup.albedo_color.a = float(tw["alpha"])
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if tw.has("clearcoat"):
				dup.clearcoat_enabled = true
				dup.clearcoat = float(tw["clearcoat"])
			mi.set_surface_override_material(i, dup)

func _spawn_character(path: String, pos: Vector3, target_h: float, is_hero: bool, kind: String) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var scene: PackedScene = scene_cache.get(path)
	if scene == null:
		scene = load(path)
		scene_cache[path] = scene
	if scene == null:
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.height = target_h
		cm.radius = target_h * 0.28
		cap.mesh = cm
		cap.material_override = _mat(Color(0.8, 0.5, 0.2) if is_hero else Color(0.4, 0.8, 0.4))
		cap.position.y = target_h * 0.5
		holder.add_child(cap)
		return holder
	var inst: Node3D = scene.instantiate()
	holder.add_child(inst)
	_style_character(inst, kind)
	var h := _node_height(inst)
	# Skinned rigs with armature scale (golem 25x) misreport mesh AABB height;
	# the skeleton bone span is the ground truth for rendered size.
	var span := _skeleton_span(inst)
	if span > 0.01:
		h = maxf(h, span * 1.12)
	if h > 0.01:
		inst.scale = Vector3.ONE * (target_h / h)
	inst.rotation.y = deg_to_rad(HERO_FACE_DEG if is_hero else ENEMY_FACE_DEG)
	# Feet planted: shift so the lowest point sits on the ground plane.
	var aabb := _node_aabb(inst)
	inst.position.y -= (aabb.position.y - pos.y)
	# Blob contact shadow (in addition to real shadows) for grounding.
	var blob := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = target_h * 0.36
	bm.bottom_radius = target_h * 0.36
	bm.height = 0.02
	blob.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0, 0, 0, 0.4)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob.material_override = bmat
	blob.position.y = 0.045
	holder.add_child(blob)
	if is_hero:
		hero_blob = blob
	else:
		enemy_blob = blob
	return holder

func _style_character(inst: Node3D, kind: String) -> void:
	match kind:
		"hero":
			_hide_hero_variants(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.06, 1.0, 0.94)}}, Color(0.55, 0.72, 1.0), 0.32)
			# Cape: deep red with emissive trim; angled toward camera side so it
			# reads from the battle angle (hero faces +x/+z quadrant).
			var cape := _find_node_named(inst, "Knight_Cape") as MeshInstance3D
			hero_cape = cape
			if cape:
				var cm := _mat(Color(0.55, 0.07, 0.1), 0.9)
				cm.emission_enabled = true
				cm.emission = Color(0.5, 0.05, 0.06)
				cm.emission_energy_multiplier = 0.45
				cape.material_override = cm
				cape.rotation.y = deg_to_rad(-16.0)
				cape.scale = cape.scale * Vector3(1.15, 1.05, 1.0)
			# Bigger sword so it reads at idle.
			var sword := _find_node_named(inst, "1H_Sword") as Node3D
			hero_sword = sword
			if sword:
				sword.scale = sword.scale * 1.3
			# Shield emblem: glowing ember disc on the visible shield.
			for mi in _each_mesh(inst):
				if mi.name.contains("Shield") and mi.visible:
					var emblem := MeshInstance3D.new()
					var em := CylinderMesh.new()
					em.top_radius = 0.09
					em.bottom_radius = 0.09
					em.height = 0.02
					emblem.mesh = em
					var emat := _mat(Color(0.6, 0.2, 0.03), 0.4)
					emat.emission_enabled = true
					emat.emission = Color(1.0, 0.5, 0.1)
					emat.emission_energy_multiplier = 1.8
					emblem.material_override = emat
					emblem.rotation.x = deg_to_rad(90.0)
					emblem.position = Vector3(0.0, 0.02, 0.06)
					mi.add_child(emblem)
					break
			# Cape cloth: separate flared panel on the chest bone (the skinned
			# Knight_Cape can't be re-posed; this guarantees cape visibility
			# from the battle camera). Sways in _process.
			var chest_att := _bone_attach(inst, ["chest"])
			if chest_att:
				var cloth := MeshInstance3D.new()
				var cbm := BoxMesh.new()
				cbm.size = Vector3(0.52, 0.95, 0.03)
				cloth.mesh = cbm
				var cmat2 := _mat(Color(0.55, 0.07, 0.1), 0.9)
				cmat2.emission_enabled = true
				cmat2.emission = Color(0.5, 0.05, 0.06)
				cmat2.emission_energy_multiplier = 0.4
				cloth.material_override = cmat2
				cloth.position = Vector3(0.0, -0.32, -0.24)
				cloth.rotation.x = deg_to_rad(14.0)
				chest_att.add_child(cloth)
				hero_cape_cloth = cloth
			# Helmet plume (bigger, sways in _process) + glowing visor slit.
			var head_att := _bone_attach(inst, ["head"])
			if head_att:
				var plume := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.14
				sm.height = 0.24
				plume.mesh = sm
				var pmat := _mat(Color(0.88, 0.13, 0.15), 0.85)
				pmat.emission_enabled = true
				pmat.emission = Color(0.6, 0.06, 0.07)
				pmat.emission_energy_multiplier = 0.5
				plume.material_override = pmat
				plume.scale = Vector3(0.75, 2.9, 2.2)
				plume.position = Vector3(0.0, 1.06, 0.1)
				plume.rotation.x = deg_to_rad(-6.0)
				head_att.add_child(plume)
				hero_plume = plume
				var visor := MeshInstance3D.new()
				var vm := BoxMesh.new()
				vm.size = Vector3(0.19, 0.035, 0.02)
				visor.mesh = vm
				var vmat := _mat(Color(0.1, 0.05, 0.0), 0.4)
				vmat.emission_enabled = true
				vmat.emission = Color(1.0, 0.62, 0.15)
				vmat.emission_energy_multiplier = 2.6
				visor.material_override = vmat
				visor.position = Vector3(0.0, 0.13, 0.21)
				head_att.add_child(visor)
		"moss_slime":
			_apply_style(inst, {
				"Main": {"set_albedo": Color(0.32, 0.78, 0.3, 0.9), "roughness": 0.16, "clearcoat": 0.7, "alpha": 0.9},
				"Main_Dark": {"set_albedo": Color(0.16, 0.45, 0.18), "roughness": 0.3},
				"Horns": {"set_albedo": Color(0.72, 0.55, 0.3)},
				"Eyes": {"set_albedo": Color(0.05, 0.05, 0.08), "roughness": 0.2},
			}, Color(0.55, 1.0, 0.6), 0.3)
			# Inner core visible through the glossy translucent body.
			var core := MeshInstance3D.new()
			var csm := SphereMesh.new()
			csm.radius = 0.16
			csm.height = 0.32
			core.mesh = csm
			var cmat := _mat(Color(0.4, 0.9, 0.35), 0.3)
			cmat.emission_enabled = true
			cmat.emission = Color(0.45, 1.0, 0.35)
			cmat.emission_energy_multiplier = 1.6
			core.material_override = cmat
			core.position = Vector3(0.0, 0.34, 0.0)
			inst.add_child(core)
			# Bigger readable eyes: glossy spheres with white glints on the face.
			var aabb := _node_aabb(inst)
			var eye_r := aabb.size.y * 0.085
			for side in [-1.0, 1.0]:
				var eye := MeshInstance3D.new()
				var esm := SphereMesh.new()
				esm.radius = eye_r
				esm.height = eye_r * 2.0
				eye.mesh = esm
				eye.material_override = _mat(Color(0.04, 0.04, 0.07), 0.12)
				eye.position = Vector3(aabb.get_center().x + side * aabb.size.x * 0.17, aabb.position.y + aabb.size.y * 0.52, aabb.position.z + aabb.size.z * 0.9)
				inst.add_child(eye)
				var glint := MeshInstance3D.new()
				var gsm := SphereMesh.new()
				gsm.radius = eye_r * 0.32
				gsm.height = eye_r * 0.64
				glint.mesh = gsm
				glint.material_override = _unshaded(Color(1, 1, 1))
				glint.position = eye.position + Vector3(eye_r * 0.3, eye_r * 0.35, eye_r * 0.75)
				inst.add_child(glint)
		"cave_goblin":
			if _enemy_asset("cave_goblin").ends_with("goblin_true.glb"):
				_apply_style(inst, {"*": {"albedo": Color(0.92, 1.05, 0.85)}}, Color(0.6, 1.0, 0.5), 0.3)
				# Dagger in the right hand bone (Arm.R_end).
				var hand_att := _bone_attach(inst, ["Arm.R_end", "Arm.R"])
				if hand_att:
					var bs := hand_att.global_transform.basis.x.length()
					var inv := 1.0 / bs if bs > 0.001 else 1.0
					var blade := MeshInstance3D.new()
					var bmesh := BoxMesh.new()
					bmesh.size = Vector3(0.035, 0.34, 0.08)
					blade.mesh = bmesh
					blade.material_override = _mat(Color(0.8, 0.82, 0.87), 0.3)
					blade.position = Vector3(0.0, 0.18, 0.0) * inv
					blade.scale = Vector3.ONE * inv
					hand_att.add_child(blade)
					var grip := MeshInstance3D.new()
					var gmesh := CylinderMesh.new()
					gmesh.top_radius = 0.028
					gmesh.bottom_radius = 0.028
					gmesh.height = 0.13
					grip.mesh = gmesh
					grip.material_override = _mat(Color(0.35, 0.22, 0.12), 0.85)
					grip.scale = Vector3.ONE * inv
					hand_att.add_child(grip)
			else:
				_style_goblin_restyle(inst)
		"ember_wolf":
			wolf_skel = _find_skeleton(inst)
			wolf_tail_bones.clear()
			if wolf_skel:
				for i in wolf_skel.get_bone_count():
					var bn := wolf_skel.get_bone_name(i).to_lower()
					if bn.contains("tail") or bn.contains("ear"):
						wolf_tail_bones.append(i)
			_apply_style(inst, {
				"Main": {"set_albedo": Color(0.17, 0.14, 0.13)},
				"Main_Light": {"set_albedo": Color(0.45, 0.3, 0.2)},
				"Eyes_Black": {"set_albedo": Color(0.2, 0.08, 0.0), "emission": Color(1.0, 0.45, 0.08), "emission_energy": 2.2},
				"Nose": {"set_albedo": Color(0.08, 0.07, 0.07), "roughness": 0.3},
			}, Color(1.0, 0.55, 0.25), 0.34)
			# Ember mane: glowing cones along the spine (inst-local space).
			var aabb := _node_aabb(inst)
			var along_x := aabb.size.x >= aabb.size.z
			var span := (aabb.size.x if along_x else aabb.size.z) * 0.42
			for i in 5:
				var spike := MeshInstance3D.new()
				var sm := CylinderMesh.new()
				sm.top_radius = 0.004
				sm.bottom_radius = 0.045
				sm.height = 0.16
				spike.mesh = sm
				var smat := _mat(Color(0.85, 0.35, 0.08), 0.6)
				smat.emission_enabled = true
				smat.emission = Color(1.0, 0.42, 0.08)
				smat.emission_energy_multiplier = 1.8
				spike.material_override = smat
				var t := -span + (2.0 * span) * float(i) / 4.0
				var center := aabb.get_center()
				if along_x:
					spike.position = Vector3(center.x + t, aabb.position.y + aabb.size.y * 0.94, center.z)
				else:
					spike.position = Vector3(center.x, aabb.position.y + aabb.size.y * 0.94, center.z + t)
				spike.rotation.z = deg_to_rad(-12.0)
				inst.add_child(spike)
			# Drifting ember motes around the wolf.
			var embers := GPUParticles3D.new()
			embers.amount = 14
			embers.lifetime = 1.6
			var epm := ParticleProcessMaterial.new()
			epm.direction = Vector3(0, 1, 0)
			epm.spread = 25.0
			epm.initial_velocity_min = 0.15
			epm.initial_velocity_max = 0.4
			epm.gravity = Vector3.ZERO
			epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			epm.emission_box_extents = Vector3(0.35, 0.15, 0.35)
			embers.process_material = epm
			var eq := QuadMesh.new()
			eq.size = Vector2(0.03, 0.03)
			var eqm := _unshaded(Color(1.0, 0.5, 0.12, 0.85))
			eqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			eq.material = eqm
			embers.draw_pass_1 = eq
			embers.position = Vector3(0.0, 0.75, 0.0)
			inst.add_child(embers)
		"obsidian_warden":
			_style_warden(inst)
		"ember_imp":
			_style_imp(inst)
		"stone_golem":
			_style_golem(inst)
		# ---- v4 roster restyles (palette identity per family) ----
		"frost_slime":
			_apply_style(inst, {"*": {"albedo": Color(0.62, 0.92, 1.05)}}, Color(0.55, 0.9, 1.0), 0.42)
		"frost_wolf":
			_apply_style(inst, {"*": {"albedo": Color(1.25, 1.32, 1.45)}}, Color(0.6, 0.9, 1.0), 0.4)
		"ice_golem":
			_style_golem(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.72, 0.95, 1.25)}}, Color(0.55, 0.9, 1.0), 0.45)
		"frost_acolyte":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.66, 0.86, 1.2)}}, Color(0.55, 0.9, 1.0), 0.45)
		"ash_hound":
			_apply_style(inst, {"*": {"albedo": Color(0.78, 0.74, 0.72)}}, Color(1.0, 0.55, 0.25), 0.35)
		"magma_imp":
			_style_imp(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.1, 0.62, 0.42)}}, Color(1.0, 0.45, 0.12), 0.5)
		"ridge_drake_whelp":
			_apply_style(inst, {"*": {"albedo": Color(1.08, 0.82, 0.66)}}, Color(1.0, 0.5, 0.2), 0.4)
		"citadel_sentinel":
			_apply_style(inst, {"*": {"albedo": Color(0.62, 0.6, 0.78)}}, Color(0.72, 0.5, 1.0), 0.45)
		"void_acolyte":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.72, 0.55, 1.05)}}, Color(0.75, 0.45, 1.0), 0.5)
		"warden_elite":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.05, 0.92, 0.7)}}, Color(1.0, 0.8, 0.35), 0.5)
		# ---- v4 bosses ----
		"boss_frost":
			_style_golem(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.7, 0.98, 1.3)}}, Color(0.55, 0.9, 1.0), 0.55)
			_add_boss_aura(inst, Color(0.45, 0.85, 1.0))
		"boss_storm":
			_apply_style(inst, {"*": {"albedo": Color(0.78, 0.88, 1.2)}}, Color(0.65, 0.8, 1.0), 0.55)
			_add_boss_aura(inst, Color(0.55, 0.75, 1.0))
		"boss_guardian":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.08, 0.95, 0.72)}}, Color(1.0, 0.82, 0.35), 0.55)
			_add_boss_aura(inst, Color(1.0, 0.78, 0.3))
		# ---- v7 Chapter 2 restyles ----
		"tide_crab":
			_apply_style(inst, {"*": {"albedo": Color(0.55, 0.95, 0.95)}}, Color(0.4, 0.95, 0.9), 0.45)
		"harbor_wraith":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.5, 0.85, 0.9)}}, Color(0.4, 0.9, 0.9), 0.5)
		"pearl_golem":
			_style_golem(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.15, 1.08, 1.05)}}, Color(1.0, 0.95, 0.85), 0.5)
		"page_wraith":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.15, 1.0, 0.75)}}, Color(1.0, 0.8, 0.4), 0.5)
		"ink_imp":
			_style_imp(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.35, 0.3, 0.5)}}, Color(0.6, 0.4, 1.0), 0.55)
		"tome_sentinel":
			_apply_style(inst, {"*": {"albedo": Color(1.0, 0.75, 0.5)}}, Color(1.0, 0.75, 0.35), 0.45)
		"comet_sprite":
			_style_imp(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.6, 0.85, 1.3)}}, Color(0.5, 0.85, 1.0), 0.6)
		"star_wolf":
			_apply_style(inst, {"*": {"albedo": Color(0.55, 0.6, 0.95)}}, Color(0.6, 0.8, 1.0), 0.5)
		"meteor_golem":
			_style_golem(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.85, 0.6, 0.5)}}, Color(1.0, 0.5, 0.15), 0.55)
		"boss_tide":
			_apply_style(inst, {"*": {"albedo": Color(0.5, 0.9, 1.0)}}, Color(0.4, 0.9, 0.95), 0.6)
			_add_boss_aura(inst, Color(0.35, 0.85, 0.9))
		"boss_star":
			_style_warden(inst)
			_apply_style(inst, {"*": {"albedo": Color(0.75, 0.8, 1.25)}}, Color(0.7, 0.85, 1.0), 0.6)
			_add_boss_aura(inst, Color(0.65, 0.8, 1.0))
		"ember_fox":
			# Ember Fox companion: Quaternius wolf retinted ember-orange.
			_apply_style(inst, {
				"Main": {"set_albedo": Color(0.85, 0.42, 0.12)},
				"Main_Light": {"set_albedo": Color(0.98, 0.85, 0.62)},
				"Eyes_Black": {"set_albedo": Color(0.15, 0.05, 0.0), "emission": Color(1.0, 0.55, 0.15), "emission_energy": 1.6},
				"Nose": {"set_albedo": Color(0.1, 0.06, 0.05), "roughness": 0.3},
			}, Color(1.0, 0.6, 0.25), 0.45)


## Boss presence: colored aura light at chest height (enrage recolors it red).
func _add_boss_aura(inst: Node3D, color: Color) -> void:
	var aura := OmniLight3D.new()
	aura.name = "BossAura"
	aura.light_color = color
	aura.light_energy = 0.9
	aura.omni_range = 3.2
	aura.position = Vector3(0.0, 1.6, 0.0)
	inst.add_child(aura)


func _style_goblin_restyle(inst: Node3D) -> void:
	# Orc restyled into a goblin (v3: longer ears, hunched lean, patched armor).
	_apply_style(inst, {
		"Orc_Main": {"set_albedo": Color(0.36, 0.66, 0.24)},
		"Orc_Secondary": {"set_albedo": Color(0.2, 0.42, 0.16)},
		"Orc_Mouth": {"set_albedo": Color(0.4, 0.14, 0.14)},
		"Belt": {"set_albedo": Color(0.35, 0.22, 0.12)},
		"Orc_Hair": {"set_albedo": Color(0.12, 0.09, 0.06)},
		"Gold": {"set_albedo": Color(0.95, 0.75, 0.25), "roughness": 0.35},
		"Eye_White": {"set_albedo": Color(0.95, 0.95, 0.9), "roughness": 0.25},
		"Eye_Black": {"set_albedo": Color(0.04, 0.04, 0.05), "roughness": 0.2},
		"Metal": {"set_albedo": Color(0.65, 0.68, 0.72), "roughness": 0.35},
		"Wood": {"set_albedo": Color(0.4, 0.27, 0.15)},
	}, Color(0.6, 1.0, 0.5), 0.3)
	var head_att := _bone_attach(inst, ["Head"])
	if head_att:
		var bs := head_att.global_transform.basis.x.length()
		var inv := 1.0 / bs if bs > 0.001 else 1.0
		for side in [-1.0, 1.0]:
			var ear := MeshInstance3D.new()
			var em := CylinderMesh.new()
			em.top_radius = 0.004
			em.bottom_radius = 0.055
			em.height = 0.46
			ear.mesh = em
			ear.material_override = _mat(Color(0.36, 0.66, 0.24), 0.8)
			ear.position = Vector3(side * 0.18, 0.17, 0.0) * inv
			ear.scale = Vector3.ONE * inv
			ear.rotation.z = deg_to_rad(side * -68.0)
			head_att.add_child(ear)
	# Hunched lean around the ground pivot.
	inst.rotation.x = deg_to_rad(7.0)
	# Dagger in the right hand.
	var hand_att := _bone_attach(inst, ["Hand.R", "LowerArm.R"])
	if hand_att:
		var bs2 := hand_att.global_transform.basis.x.length()
		var inv2 := 1.0 / bs2 if bs2 > 0.001 else 1.0
		var blade := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.03, 0.3, 0.07)
		blade.mesh = bmesh
		blade.material_override = _mat(Color(0.78, 0.8, 0.85), 0.3)
		blade.position = Vector3(0.0, 0.16, 0.0) * inv2
		blade.scale = Vector3.ONE * inv2
		hand_att.add_child(blade)
		var grip := MeshInstance3D.new()
		var gmesh := CylinderMesh.new()
		gmesh.top_radius = 0.025
		gmesh.bottom_radius = 0.025
		gmesh.height = 0.12
		grip.mesh = gmesh
		grip.material_override = _mat(Color(0.35, 0.22, 0.12), 0.85)
		grip.scale = Vector3.ONE * inv2
		hand_att.add_child(grip)


func _style_warden(inst: Node3D) -> void:
	# KayKit Mage restyled as an obsidian construct: dark blue-black
	# multiply over the texture, emissive cyan core + staff orb + rune ring.
	for hide_name in ["Spellbook", "Spellbook_open", "1H_Wand"]:
		var hn := _find_node_named(inst, hide_name) as Node3D
		if hn:
			hn.visible = false
	_apply_style(inst, {"*": {"albedo": Color(0.3, 0.34, 0.52), "roughness": 0.55}}, Color(0.35, 0.85, 1.0), 0.4)
	var chest_att := _bone_attach(inst, ["chest"])
	if chest_att:
		var core := MeshInstance3D.new()
		var csm := SphereMesh.new()
		csm.radius = 0.075
		csm.height = 0.15
		core.mesh = csm
		var cmat := _mat(Color(0.1, 0.3, 0.4), 0.3)
		cmat.emission_enabled = true
		cmat.emission = Color(0.25, 0.85, 1.0)
		cmat.emission_energy_multiplier = 3.0
		core.material_override = cmat
		core.position = Vector3(0.0, 0.05, 0.16)
		chest_att.add_child(core)
		warden_core = core
	var hand_att := _bone_attach(inst, ["hand.r", "handslot.r"])
	if hand_att:
		var orb := MeshInstance3D.new()
		var osm := SphereMesh.new()
		osm.radius = 0.09
		osm.height = 0.18
		orb.mesh = osm
		var omat := _mat(Color(0.1, 0.3, 0.4), 0.25)
		omat.emission_enabled = true
		omat.emission = Color(0.3, 0.9, 1.0)
		omat.emission_energy_multiplier = 3.4
		orb.material_override = omat
		orb.position = Vector3(0.0, 0.95, 0.0)
		hand_att.add_child(orb)
		warden_orb = orb
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.3, 0.85, 1.0)
		glow.light_energy = 0.9
		glow.omni_range = 3.2
		glow.position = orb.position
		hand_att.add_child(glow)
	# Rune ring at the feet (rotates in _process) — brighter in v3.
	warden_rune = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.74
	warden_rune.mesh = tm
	var rmat := _mat(Color(0.1, 0.3, 0.4), 0.4)
	rmat.emission_enabled = true
	rmat.emission = Color(0.25, 0.8, 1.0)
	rmat.emission_energy_multiplier = 2.8
	warden_rune.material_override = rmat
	warden_rune.position = Vector3(0.0, 0.06, 0.0)
	warden_rune.rotation.x = deg_to_rad(90.0)
	inst.add_child(warden_rune)


func _style_imp(inst: Node3D) -> void:
	# Ember Imp: fiery red-orange treatment + horns + ember motes. Works on a
	# true imp/demon model or the skeleton fallback (bone-white -> ember-tinted).
	var asset := _enemy_asset("ember_imp")
	if asset.ends_with("skeleton.glb"):
		_apply_style(inst, {"*": {"albedo": Color(1.05, 0.72, 0.5), "roughness": 0.7}}, Color(1.0, 0.5, 0.2), 0.38)
	elif asset.ends_with("slime.glb"):
		# Slime fallback: fiery magma-blob palette so it never reads as the
		# Glade slime.
		_apply_style(inst, {
			"Main": {"set_albedo": Color(0.92, 0.38, 0.12, 0.92), "roughness": 0.2, "clearcoat": 0.6, "alpha": 0.92, "emission": Color(0.9, 0.3, 0.05), "emission_energy": 0.55},
			"Main_Dark": {"set_albedo": Color(0.5, 0.16, 0.05), "roughness": 0.35},
			"Horns": {"set_albedo": Color(0.2, 0.09, 0.05)},
			"Eyes": {"set_albedo": Color(0.1, 0.03, 0.0), "emission": Color(1.0, 0.5, 0.08), "emission_energy": 1.6},
		}, Color(1.0, 0.5, 0.2), 0.4)
	else:
		_apply_style(inst, {"*": {"albedo": Color(1.1, 0.62, 0.42)}}, Color(1.0, 0.5, 0.2), 0.38)
	# Horns on the head bone (only for fallbacks — the true demon has its own).
	var head_att := _bone_attach(inst, ["Head", "head"]) if not asset.ends_with("imp.glb") else null
	if head_att:
		var bs := head_att.global_transform.basis.x.length()
		var inv := 1.0 / bs if bs > 0.001 else 1.0
		for side in [-1.0, 1.0]:
			var horn := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.004
			hm.bottom_radius = 0.04
			hm.height = 0.3
			horn.mesh = hm
			horn.material_override = _mat(Color(0.25, 0.1, 0.06), 0.6)
			horn.position = Vector3(side * 0.13, 0.3, 0.0) * inv
			horn.scale = Vector3.ONE * inv
			horn.rotation.z = deg_to_rad(side * -28.0)
			head_att.add_child(horn)
	# Ember motes.
	var embers := GPUParticles3D.new()
	embers.amount = 16
	embers.lifetime = 1.4
	var epm := ParticleProcessMaterial.new()
	epm.direction = Vector3(0, 1, 0)
	epm.spread = 30.0
	epm.initial_velocity_min = 0.2
	epm.initial_velocity_max = 0.5
	epm.gravity = Vector3.ZERO
	epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	epm.emission_box_extents = Vector3(0.3, 0.4, 0.3)
	embers.process_material = epm
	var eq := QuadMesh.new()
	eq.size = Vector2(0.032, 0.032)
	var eqm := _unshaded(Color(1.0, 0.52, 0.14, 0.9))
	eqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	eq.material = eqm
	embers.draw_pass_1 = eq
	embers.position = Vector3(0.0, 0.7, 0.0)
	inst.add_child(embers)


func _style_golem(inst: Node3D) -> void:
	# Stone Golem: gray rock treatment + glowing lava core + crystal shoulder.
	var is_warden_fallback := _enemy_asset("stone_golem").ends_with("warden_mage.glb")
	if is_warden_fallback:
		for hide_name in ["Spellbook", "Spellbook_open", "1H_Wand"]:
			var hn := _find_node_named(inst, hide_name) as Node3D
			if hn:
				hn.visible = false
		_apply_style(inst, {"*": {"albedo": Color(0.42, 0.4, 0.42), "roughness": 0.95}}, Color(1.0, 0.55, 0.25), 0.3)
	else:
		_apply_style(inst, {"*": {"albedo": Color(0.85, 0.83, 0.85), "roughness": 0.95}}, Color(1.0, 0.55, 0.25), 0.3)
	var chest_att := _bone_attach(inst, ["chest", "Chest", "Spine", "spine", "Body", "Center"])
	if chest_att:
		# Golem rig carries a 25x armature scale — compensate so the core
		# stays a small glowing heart, not a balloon.
		var bs := chest_att.global_transform.basis.x.length()
		var inv := 1.0 / bs if bs > 0.001 else 1.0
		var core := MeshInstance3D.new()
		var csm := SphereMesh.new()
		csm.radius = 0.09
		csm.height = 0.18
		core.mesh = csm
		var cmat := _mat(Color(0.5, 0.15, 0.02), 0.35)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.42, 0.06)
		cmat.emission_energy_multiplier = 3.0
		core.material_override = cmat
		core.position = Vector3(0.0, 0.05, 0.18) * inv
		core.scale = Vector3.ONE * inv
		chest_att.add_child(core)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.45, 0.12)
		glow.light_energy = 0.8
		glow.omni_range = 3.0
		glow.position = core.position
		chest_att.add_child(glow)


func _hide_hero_variants(root: Node) -> void:
	var hide := ["2H_Sword", "1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"]
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and hide.has(cur.name):
			(cur as Node3D).visible = false
		for c in cur.get_children():
			stack.append(c)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r:
			return r
	return null

func _play_anim(ap: AnimationPlayer, names: Array[String]) -> bool:
	if ap == null:
		return false
	for want in names:
		for have in ap.get_animation_list():
			if have.to_lower().contains(want):
				ap.play(have, 0.15)
				return true
	return false

func _start_idle(node: Node3D, ap: AnimationPlayer, is_hero: bool) -> void:
	_play_anim(ap, ["idle", "breath", "stand"])
	# Breathing + weight shift layered over the skeletal idle (feet stay planted:
	# micro scale on the inner model, tiny holder sway).
	var inst := node.get_child(0) as Node3D if node.get_child_count() > 0 else node
	var tw := create_tween().bind_node(node).set_loops()
	var amp := 0.02 if is_hero else 0.03
	tw.tween_property(node, "position:y", amp, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position:y", 0.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle_tweens.append(tw)
	if inst:
		var base_sy := inst.scale.y
		var tw2 := create_tween().bind_node(inst).set_loops()
		tw2.tween_property(inst, "scale:y", base_sy * 1.018, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw2.tween_property(inst, "scale:y", base_sy, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		idle_tweens.append(tw2)

func _start_slime_squash() -> void:
	if enemy_inst == null:
		return
	var base := enemy_inst.scale
	var tw := create_tween().bind_node(enemy_inst).set_loops()
	tw.tween_property(enemy_inst, "scale", Vector3(base.x * 1.07, base.y * 0.9, base.z * 1.07), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(enemy_inst, "scale", Vector3(base.x * 0.96, base.y * 1.06, base.z * 0.96), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle_tweens.append(tw)

func _kill_idles() -> void:
	for tw in idle_tweens:
		if tw and tw.is_valid():
			tw.kill()
	idle_tweens.clear()

# ---------------------------------------------------------------- particles
func _make_burst(color: Color, amount: int, speed: float, size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = speed * 0.5
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -4.5, 0)
	pm.scale_min = size * 0.6
	pm.scale_max = size
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size * 2.2, size * 2.2)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = color
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	p.draw_pass_1 = quad
	p.emitting = false
	add_child(p)
	return p

func _build_particles() -> void:
	hit_particles = _make_burst(Color(1.0, 0.75, 0.3), 22, 3.2, 0.05)
	heal_particles = _make_burst(Color(0.45, 1.0, 0.55), 26, 1.6, 0.045)
	burst_particles = _make_burst(Color(1.0, 0.45, 0.15), 36, 4.2, 0.07)
	dust_particles = _make_burst(Color(0.62, 0.55, 0.42, 0.7), 20, 1.3, 0.06)
	confetti_particles = _make_burst(Color(1.0, 0.8, 0.25), 40, 3.4, 0.055)
	var cpm := confetti_particles.process_material as ParticleProcessMaterial
	cpm.color_ramp = _confetti_ramp()

func _confetti_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	g.colors = PackedColorArray([Color(1, 0.6, 0.15), Color(0.4, 0.85, 1), Color(0.55, 1, 0.5), Color(1, 0.45, 0.75)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _burst_at(p: GPUParticles3D, pos: Vector3) -> void:
	p.position = pos
	p.restart()
	p.emitting = true

func _float_text(text: String, pos: Vector3, color: Color, big: bool = false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 128 if big else 96
	l.modulate = color
	l.outline_size = 16
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	l.scale = Vector3.ONE * 0.55
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * PolishV5.crit_pop_scale(big), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.1)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(l, "position:y", pos.y + 1.1, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.tween_property(l, "modulate:a", 0.0, 0.95).set_delay(0.2)
	tw2.chain().tween_callback(l.queue_free)

func _flash(node: Node3D, color: Color) -> void:
	var mats: Array[StandardMaterial3D] = []
	for mi in _each_mesh(node):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m == null:
				m = mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m:
				var dup := m.duplicate() as StandardMaterial3D
				dup.emission_enabled = true
				dup.emission = color
				dup.emission_energy_multiplier = 2.2
				mi.set_surface_override_material(i, dup)
				mats.append(dup)
	if mats.is_empty():
		return
	var tw := create_tween()
	tw.tween_interval(0.14)
	tw.tween_callback(func() -> void:
		for m in mats:
			m.emission_energy_multiplier = 0.0)

func _hit_stop(duration: float = 0.07) -> void:
	Engine.time_scale = 0.06
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = speed_mult

func _camera_punch() -> void:
	var tw := create_tween()
	tw.tween_property(camera, "fov", 34.0, 0.09)
	tw.tween_property(camera, "fov", 48.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- UI
func _style_btn(b: Button, bg: Color) -> void:
	# v7: visible keyboard/gamepad focus ring.
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0, 0, 0, 0)
	fsb.border_color = Color(1.0, 0.9, 0.4)
	fsb.set_border_width_all(5)
	fsb.set_corner_radius_all(14)
	fsb.draw_center = false
	b.add_theme_stylebox_override("focus", fsb)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(18)
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.shadow_size = 8
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_offset = Vector2(0, 4)
	b.custom_minimum_size = Vector2(0, UxV6.BATTLE_BTN_H)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = bg.lightened(0.15)
	b.add_theme_stylebox_override("hover", sbh)
	var sbp := sb.duplicate() as StyleBoxFlat
	sbp.bg_color = bg.darkened(0.12)
	b.add_theme_stylebox_override("pressed", sbp)
	var sbd := sb.duplicate() as StyleBoxFlat
	sbd.bg_color = bg.darkened(0.45)
	b.add_theme_stylebox_override("disabled", sbd)
	var sbf := sb.duplicate() as StyleBoxFlat
	sbf.border_color = Color(1.0, 0.85, 0.3)
	sbf.set_border_width_all(4)
	b.add_theme_stylebox_override("focus", sbf)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_font_size_override("font_size", UxV6.BATTLE_BTN_FONT)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	_wire_press_feedback(b)


## v6: press scale feedback on every styled button (wired once).
func _wire_press_feedback(b: Button) -> void:
	if b.has_meta("v6_press_wired"):
		return
	b.set_meta("v6_press_wired", true)
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE * 0.94, 0.05))
	b.button_up.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

func _hp_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.custom_minimum_size = Vector2(0, 56)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.1, 0.85)
	bg.corner_radius_top_left = 8
	bg.corner_radius_top_right = 8
	bg.corner_radius_bottom_left = 8
	bg.corner_radius_bottom_right = 8
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.corner_radius_top_left = 8
	fg.corner_radius_top_right = 8
	fg.corner_radius_bottom_left = 8
	fg.corner_radius_bottom_right = 8
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

func _hp_stack(color: Color) -> Array:
	# Ghost (white trailing) bar behind the real bar.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 56)
	var ghost := _hp_bar(Color(0.95, 0.95, 0.95, 0.9))
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(ghost)
	var bar := _hp_bar(color)
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(bar)
	# v6: segment ticks every 25%.
	for frac in UxV6.hp_tick_fractions():
		var tick := ColorRect.new()
		tick.color = Color(0, 0, 0, 0.55)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.anchor_left = frac
		tick.anchor_right = frac
		tick.anchor_top = 0.0
		tick.anchor_bottom = 1.0
		tick.offset_left = -2
		tick.offset_right = 2
		holder.add_child(tick)
	return [holder, bar, ghost]

func _set_hp(bar: ProgressBar, ghost: ProgressBar, value: int, maxv: int) -> void:
	bar.max_value = maxv
	ghost.max_value = maxv
	var old := bar.value
	bar.value = value
	if value < old:
		var tw := create_tween()
		tw.tween_interval(0.45)
		tw.tween_property(ghost, "value", float(value), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ghost_tweens.append(tw)
	else:
		ghost.value = value

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	# Low-HP vignette (radial red edges).
	vignette = TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.6, 0.0, 0.0, 0.0), Color(0.6, 0.0, 0.0, 0.85)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 256
	gtex.height = 256
	vignette.texture = gtex
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.0
	ui_layer.add_child(vignette)

	# v3: screen-space red flash when the hero takes damage.
	hit_flash = ColorRect.new()
	hit_flash.color = Color(0.85, 0.08, 0.05, 0.0)
	hit_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hit_flash)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	ui_layer.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	ui_root = root

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = "EMBER QUEST"
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.1))
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	gold_label = Label.new()
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_label.clip_text = false
	gold_label.add_theme_font_size_override("font_size", 40)
	gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	gold_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	gold_label.add_theme_constant_override("outline_size", 6)
	top.add_child(gold_label)
	root.add_child(top)

	# v3 top bar: area switch, battle speed, sound mute + combo counter.
	var bar2 := HBoxContainer.new()
	bar2.add_theme_constant_override("separation", 14)
	var area_btn := Button.new()
	area_btn.text = "Area: Glade"
	area_btn.add_theme_font_size_override("font_size", 36)
	area_btn.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
	area_btn.pressed.connect(func() -> void:
		_sfx("ui_confirm", -5.0)
		_cycle_area(area_btn))
	bar2.add_child(area_btn)
	var speed_btn := Button.new()
	speed_btn.text = "Speed 1x"
	speed_btn.add_theme_font_size_override("font_size", 36)
	speed_btn.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
	speed_btn.pressed.connect(func() -> void:
		speed_mult = 2.0 if speed_mult < 1.5 else 1.0
		Engine.time_scale = speed_mult
		speed_btn.text = "Speed %dx" % int(speed_mult)
		_save_settings()
		_sfx("click", -5.0))
	bar2.add_child(speed_btn)
	var sound_btn := Button.new()
	sound_btn.text = "Sound OFF" if muted else "Sound ON"
	sound_btn.add_theme_font_size_override("font_size", 36)
	sound_btn.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
	sound_btn.pressed.connect(func() -> void:
		_set_muted(not muted)
		sound_btn.text = "Sound OFF" if muted else "Sound ON"
		if not muted:
			_sfx("ui_confirm", -5.0))
	bar2.add_child(sound_btn)
	auto_button = Button.new()
	auto_button.text = "Auto: ON" if auto_battle else "Auto: OFF"
	auto_button.add_theme_font_size_override("font_size", 36)
	auto_button.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
	auto_button.pressed.connect(func() -> void:
		auto_battle = not auto_battle
		_auto_acc = 0.0
		auto_button.text = "Auto: ON" if auto_battle else "Auto: OFF"
		_save_settings()
		_sfx("click", -5.0)
		_toast("Auto-battle ON — your hero fights on their own." if auto_battle else "Auto-battle OFF — you are in control."))
	bar2.add_child(auto_button)
	var bar_spacer := Control.new()
	bar_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar2.add_child(bar_spacer)
	combo_label = Label.new()
	combo_label.text = ""
	combo_label.add_theme_font_size_override("font_size", 46)
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.2))
	combo_label.modulate.a = 0.0
	bar2.add_child(combo_label)
	root.add_child(bar2)
	_area_button = area_btn
	_speed_button = speed_btn
	_sound_button = sound_btn

	# Enemy plate: medallion (initial) + name/level.
	var plate := HBoxContainer.new()
	plate.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_theme_constant_override("separation", 14)
	var medallion := Panel.new()
	medallion.custom_minimum_size = Vector2(96, 96)
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.16, 0.3, 0.18)
	msb.border_color = Color(1.0, 0.75, 0.3)
	msb.set_border_width_all(4)
	msb.set_corner_radius_all(48)
	msb.shadow_size = 5
	msb.shadow_color = Color(0, 0, 0, 0.45)
	medallion.add_theme_stylebox_override("panel", msb)
	medallion_label = Label.new()
	medallion_label.text = "S"
	medallion_label.add_theme_font_size_override("font_size", 56)
	medallion_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medallion_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	medallion_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	medallion.add_child(medallion_label)
	plate.add_child(medallion)
	enemy_name_label = Label.new()
	enemy_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_name_label.add_theme_font_size_override("font_size", 52)
	enemy_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	enemy_name_label.add_theme_constant_override("outline_size", 6)
	enemy_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(enemy_name_label)
	root.add_child(plate)
	enemy_plate = plate
	var estack := _hp_stack(Color(0.92, 0.3, 0.3))
	root.add_child(estack[0])
	enemy_hp_holder = estack[0]
	enemy_hp_bar = estack[1]
	enemy_hp_ghost = estack[2]
	enemy_hp_text = Label.new()
	enemy_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_hp_text.add_theme_font_size_override("font_size", 38)
	enemy_hp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	enemy_hp_text.add_theme_constant_override("outline_size", 6)
	root.add_child(enemy_hp_text)
	# v6: enemy intent telegraph + status chips.
	intent_label = Label.new()
	intent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intent_label.add_theme_font_size_override("font_size", 40)
	intent_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	intent_label.add_theme_constant_override("outline_size", 6)
	intent_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	intent_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	intent_label.add_theme_constant_override("outline_size", 6)
	root.add_child(intent_label)
	status_row = HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 10)
	root.add_child(status_row)
	# Enemy plate stays hidden until the first battle begins (title is clean).
	plate.visible = false
	enemy_hp_holder.visible = false
	enemy_hp_text.visible = false

	banner_label = Label.new()
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 60)
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	root.add_child(banner_label)

	turn_label = Label.new()
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_label.add_theme_font_size_override("font_size", 42)
	turn_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	turn_label.modulate.a = 0.0
	root.add_child(turn_label)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mid_spacer)

	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = true
	log_label.scroll_active = false
	log_label.add_theme_font_size_override("normal_font_size", 36)
	log_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	log_label.add_theme_constant_override("outline_size", 8)
	log_label.custom_minimum_size = Vector2(0, 118)
	root.add_child(log_label)

	var hstack := _hp_stack(Color(0.3, 0.85, 0.4))
	root.add_child(hstack[0])
	hero_hp_bar = hstack[1]
	hero_hp_ghost = hstack[2]
	hero_hp_text = Label.new()
	hero_hp_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_hp_text.add_theme_font_size_override("font_size", 36)
	hero_hp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hero_hp_text.add_theme_constant_override("outline_size", 10)
	var hero_hp_panel := PanelContainer.new()
	var hpsb := StyleBoxFlat.new()
	hpsb.bg_color = Color(0.03, 0.05, 0.06, 0.72)
	hpsb.set_corner_radius_all(10)
	hpsb.content_margin_left = 14
	hpsb.content_margin_right = 14
	hpsb.content_margin_top = 6
	hpsb.content_margin_bottom = 6
	hero_hp_panel.add_theme_stylebox_override("panel", hpsb)
	hero_hp_panel.add_child(hero_hp_text)
	root.add_child(hero_hp_panel)

	# v4: XP bar under hero HP.
	var xp_spacer := Control.new()
	xp_spacer.custom_minimum_size = Vector2(0, 8)
	root.add_child(xp_spacer)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 28)
	xp_bar.max_value = 100
	xp_bar.value = 0
	xp_bar.show_percentage = false
	var xbg := StyleBoxFlat.new()
	xbg.bg_color = Color(0.08, 0.08, 0.14, 0.85)
	xbg.set_corner_radius_all(6)
	xp_bar.add_theme_stylebox_override("background", xbg)
	var xfill := StyleBoxFlat.new()
	xfill.bg_color = Color(0.55, 0.45, 0.95)
	xfill.set_corner_radius_all(6)
	xp_bar.add_theme_stylebox_override("fill", xfill)
	root.add_child(xp_bar)
	xp_text = Label.new()
	xp_text.add_theme_font_size_override("font_size", 32)
	xp_text.add_theme_color_override("font_color", Color(0.75, 0.7, 1.0))
	xp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	xp_text.add_theme_constant_override("outline_size", 10)
	root.add_child(xp_text)

	# v4: inventory strip (tap potion/elixir = use).
	inv_strip = ShopScreen.build_inventory_strip(logic.hero)
	inv_strip.use_potion_requested.connect(func() -> void:
		_sfx("click", -6.0)
		_on_action("potion"))
	inv_strip.use_elixir_requested.connect(_use_elixir)
	root.add_child(inv_strip)
	# v7: greater potion / revive feather strip.
	var gp_row := HBoxContainer.new()
	gp_row.name = "GreaterPotionRow"
	gp_row.add_theme_constant_override("separation", 14)
	var gp_btn := Button.new()
	gp_btn.name = "GreaterPotionBtn"
	gp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gp_btn.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
	_style_btn(gp_btn, Color(0.2, 0.55, 0.35))
	gp_btn.pressed.connect(func() -> void: _use_greater_potion())
	gp_row.add_child(gp_btn)
	var feather_lab := Label.new()
	feather_lab.name = "FeatherLabel"
	feather_lab.add_theme_font_size_override("font_size", 34)
	feather_lab.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	feather_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gp_row.add_child(feather_lab)
	root.add_child(gp_row)

	# v6: hold-to-preview line above the action grid.
	preview_label = Label.new()
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_label.add_theme_font_size_override("font_size", 36)
	preview_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	preview_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	preview_label.add_theme_constant_override("outline_size", 6)
	preview_label.text = _tr("hold_to_preview")
	var preview_panel := PanelContainer.new()
	var pvsb := StyleBoxFlat.new()
	pvsb.bg_color = Color(0.03, 0.05, 0.06, 0.88)
	pvsb.set_corner_radius_all(12)
	pvsb.content_margin_left = 18
	pvsb.content_margin_right = 18
	pvsb.content_margin_top = 10
	pvsb.content_margin_bottom = 10
	preview_panel.add_theme_stylebox_override("panel", pvsb)
	preview_panel.add_child(preview_label)
	root.add_child(preview_panel)
	# v6: guided tutorial bar (hidden unless the tutorial is running).
	tutorial_bar = PanelContainer.new()
	tutorial_bar.name = "TutorialBar"
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.05, 0.1, 0.14, 0.97)
	tsb.border_color = Color(1.0, 0.85, 0.3)
	tsb.set_border_width_all(3)
	tsb.set_corner_radius_all(16)
	tsb.content_margin_left = 24
	tsb.content_margin_right = 24
	tsb.content_margin_top = 16
	tsb.content_margin_bottom = 16
	tutorial_bar.add_theme_stylebox_override("panel", tsb)
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 10)
	tutorial_bar.add_child(tvb)
	tutorial_prompt = Label.new()
	tutorial_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_prompt.add_theme_font_size_override("font_size", 40)
	tutorial_prompt.add_theme_color_override("font_color", Color.WHITE)
	tvb.add_child(tutorial_prompt)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 14)
	tvb.add_child(trow)
	tutorial_progress = Label.new()
	tutorial_progress.add_theme_font_size_override("font_size", 34)
	tutorial_progress.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	tutorial_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutorial_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trow.add_child(tutorial_progress)
	var skip_btn := Button.new()
	skip_btn.name = "TutorialSkip"
	skip_btn.text = "Skip Tutorial"
	skip_btn.add_theme_font_size_override("font_size", 36)
	skip_btn.custom_minimum_size = Vector2(280, UxV6.TOP_BTN_H)
	skip_btn.pressed.connect(func() -> void: _skip_tutorial())
	trow.add_child(skip_btn)
	tutorial_bar.visible = false
	root.add_child(tutorial_bar)
	# v6: action grid wrapped for one-hand anchoring.
	grid_row = HBoxContainer.new()
	grid_row.add_theme_constant_override("separation", 0)
	root.add_child(grid_row)
	grid_spacer_l = Control.new()
	grid_spacer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_row.add_child(grid_spacer_l)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_row.add_child(grid)
	action_grid = grid
	grid_spacer_r = Control.new()
	grid_spacer_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_row.add_child(grid_spacer_r)
	var defs := [
		["attack", "Attack", UxV6.COL_ATTACK],
		["quick", "Quick Strike", UxV6.COL_QUICK],
		["fireburst", "Fireburst", UxV6.COL_FIREBURST],
		["evade", "Evasive Roll", UxV6.COL_EVADE],
		["defend", "Defend", UxV6.COL_DEFEND],
		["potion", "Potion", UxV6.COL_POTION],
	]
	for d in defs:
		var b := Button.new()
		b.text = d[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_btn(b, d[2])
		var key: String = d[0]
		b.pressed.connect(func() -> void:
			_sfx("click", -6.0)
			_pop_button(b)
			_on_action(key))
		b.button_down.connect(func() -> void:
			_hold_key = key
			_hold_t = 0.0)
		b.button_up.connect(func() -> void:
			if _hold_key == key:
				_hold_key = "")
		b.mouse_entered.connect(func() -> void: _show_preview(key))
		# Cooldown sweep overlay (dark veil shrinking as cooldown drains).
		var veil := ColorRect.new()
		veil.color = Color(0, 0, 0, 0.34)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.anchor_left = 0.0
		veil.anchor_right = 1.0
		veil.anchor_top = 1.0
		veil.anchor_bottom = 1.0
		veil.offset_top = 0.0
		veil.offset_bottom = 0.0
		b.add_child(veil)
		cd_overlays[key] = veil
		grid.add_child(b)
		buttons[key] = b

	# v7: gamepad/keyboard focus navigation across the action grid.
	var focus_order := ["attack", "quick", "fireburst", "evade", "defend", "potion"]
	for i in focus_order.size():
		var fb := buttons[focus_order[i]] as Button
		fb.focus_mode = Control.FOCUS_ALL
		var col := i % 2
		var row := i / 2
		fb.focus_neighbor_left = fb.get_path_to(buttons[focus_order[i - 1]] as Button) if col == 1 else fb.get_path_to(fb)
		fb.focus_neighbor_right = fb.get_path_to(buttons[focus_order[i + 1]] as Button) if col == 0 else fb.get_path_to(fb)
		fb.focus_neighbor_top = fb.get_path_to(buttons[focus_order[i - 2]] as Button) if row > 0 else fb.get_path_to(fb)
		fb.focus_neighbor_bottom = fb.get_path_to(buttons[focus_order[i + 2]] as Button) if row < 2 else fb.get_path_to(fb)
	next_button = Button.new()
	next_button.text = _tr("next_foe")
	_style_btn(next_button, Color(0.85, 0.55, 0.08))
	next_button.visible = false
	next_button.pressed.connect(_on_next)
	root.add_child(next_button)

	# v4: full-screen fade layer for transitions (topmost, input-transparent).
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(fade_rect)
	# v4: accessibility pass over the freshly built UI.
	a11y.apply_to_control_tree(ui_root)

func _pop_button(b: Button) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * 0.92, 0.06)
	tw.tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _show_turn(text: String) -> void:
	turn_label.text = text
	var tw := create_tween()
	tw.tween_property(turn_label, "modulate:a", 1.0, 0.18)
	tw.tween_interval(0.85)
	tw.tween_property(turn_label, "modulate:a", 0.0, 0.35)

func _show_title() -> void:
	title_area = stage_area
	reset_armed = false
	title_panel = PanelContainer.new()
	title_panel.anchor_left = 0.5
	title_panel.anchor_right = 0.5
	title_panel.anchor_top = 0.5
	title_panel.anchor_bottom = 0.5
	title_panel.set_meta("v7_max_w", 940.0)
	title_panel.set_meta("v7_max_h", 1600.0)
	_clamp_centered(title_panel, 940.0, 1600.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	var t := Label.new()
	t.text = "EMBER QUEST"
	t.add_theme_font_size_override("font_size", 72)
	t.add_theme_color_override("font_color", Color(1.0, 0.62, 0.1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	title_glow_tween = create_tween().bind_node(t).set_loops()
	title_glow_tween.tween_property(t, "modulate", Color(1.25, 1.15, 0.85), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	title_glow_tween.tween_property(t, "modulate", Color(1.0, 0.82, 0.6), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var s := Label.new()
	s.text = "Godot 3D prototype v7 — Chapter 2"
	s.add_theme_font_size_override("font_size", 34)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	_title_save_label = Label.new()
	_title_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_save_label.add_theme_font_size_override("font_size", 34)
	_title_save_label.add_theme_color_override("font_color", Color(0.8, 0.9, 0.8))
	_refresh_title_save_label()
	vb.add_child(_title_save_label)
	_title_area_label = Label.new()
	_title_area_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_area_label.add_theme_font_size_override("font_size", 38)
	_title_area_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	vb.add_child(_title_area_label)
	# v4: world map / shop / hero entry points.
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 14)
	for spec in [["World Map", "map"], ["Shop", "shop"], ["Hero", "hero"]]:
		var nb := Button.new()
		nb.text = String(spec[0]) + ("  NEW" if not bool(visited_screens.get(String(spec[1]), false)) else "")
		nb.add_theme_font_size_override("font_size", 38)
		nb.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var which: String = spec[1]
		nb.pressed.connect(func() -> void:
			if which == "map":
				_show_map()
			elif which == "shop":
				_show_shop()
			else:
				_show_hero())
		nav_row.add_child(nb)
	vb.add_child(nav_row)
	# v5: quests / modes / customize / settings entry points.
	var nav2 := HBoxContainer.new()
	nav2.add_theme_constant_override("separation", 14)
	for spec in [["Quests", "quests"], ["Modes", "modes"], ["Customize", "custom"], ["Settings", "settings"]]:
		var nb2 := Button.new()
		nb2.text = String(spec[0]) + ("  NEW" if String(spec[1]) in UxV6.BADGE_SCREENS and not bool(visited_screens.get(String(spec[1]), false)) else "")
		nb2.add_theme_font_size_override("font_size", 38)
		nb2.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
		nb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var which2: String = spec[1]
		nb2.pressed.connect(func() -> void:
			_sfx("click", -5.0)
			if which2 == "quests":
				_show_quests()
			elif which2 == "modes":
				_show_modes()
			elif which2 == "custom":
				_show_customize()
			else:
				_show_settings())
		nav2.add_child(nb2)
	vb.add_child(nav2)
	# v7: crafting / companion / achievements entry points.
	var nav3 := HBoxContainer.new()
	nav3.add_theme_constant_override("separation", 14)
	for spec in [[_tr("crafting"), "craft"], [_tr("companion"), "companion"], [_tr("achievements"), "ach"]]:
		var nb3 := Button.new()
		nb3.text = String(spec[0])
		nb3.add_theme_font_size_override("font_size", 36)
		nb3.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
		nb3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var which3: String = spec[1]
		nb3.pressed.connect(func() -> void:
			_sfx("click", -5.0)
			if which3 == "craft":
				_show_crafting()
			elif which3 == "companion":
				_show_companion()
			else:
				_show_achievements())
		nav3.add_child(nb3)
	vb.add_child(nav3)
	_refresh_title_area_label()
	var start_btn := Button.new()
	start_btn.text = "START BATTLE"
	start_btn.add_theme_font_size_override("font_size", 54)
	start_btn.custom_minimum_size = Vector2(0, UxV6.START_BTN_H)
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.85, 0.45, 0.08)
	ssb.set_corner_radius_all(14)
	ssb.shadow_size = 6
	ssb.shadow_color = Color(0, 0, 0, 0.45)
	ssb.shadow_offset = Vector2(0, 3)
	start_btn.add_theme_stylebox_override("normal", ssb)
	var ssb2 := ssb.duplicate() as StyleBoxFlat
	ssb2.bg_color = Color(0.95, 0.55, 0.12)
	start_btn.add_theme_stylebox_override("hover", ssb2)
	start_btn.add_theme_stylebox_override("pressed", ssb2)
	start_btn.add_theme_color_override("font_color", Color.WHITE)
	start_btn.pressed.connect(func() -> void:
		_sfx("ui_confirm", -4.0)
		_begin_from_title(title_area))
	vb.add_child(start_btn)
	if int(logic.hero.get("total_victories", 0)) >= 3:
		var boss_btn := Button.new()
		boss_btn.text = "⚔ CHALLENGE BOSS"
		boss_btn.add_theme_font_size_override("font_size", 34)
		boss_btn.custom_minimum_size = Vector2(0, 92)
		_style_btn(boss_btn, Color(0.55, 0.2, 0.55))
		boss_btn.pressed.connect(func() -> void:
			_sfx("ui_confirm", -4.0)
			_start_boss_battle())
		vb.add_child(boss_btn)
	# v5: accessibility/audio/speed consolidated into the Settings panel.
	var settings_btn := Button.new()
	settings_btn.text = "Settings (sound · display · speed)"
	settings_btn.add_theme_font_size_override("font_size", 36)
	settings_btn.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
	settings_btn.pressed.connect(func() -> void:
		_sfx("click", -5.0)
		_show_settings())
	vb.add_child(settings_btn)
	var reset_btn := Button.new()
	reset_btn.text = "Reset save"
	reset_btn.add_theme_font_size_override("font_size", 34)
	reset_btn.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
	reset_btn.pressed.connect(func() -> void:
		if not reset_armed:
			reset_armed = true
			reset_btn.text = "Tap again to confirm reset"
			_sfx("ui_back", -5.0)
			return
		GameLogic.reset_save()
		logic.new_game()
		prog = Progression.new(logic.hero)
		crafting_state = CraftingV7.default_state()
		companion_state = CompanionV7.default_state()
		achievements_state = AchievementsV7.default_state()
		story_state = StoryV5.default_state()
		modes_bests = ModesV5.bests_default()
		_spawn_companion()
		_refresh_crit()
		save_loaded = false
		title_area = AREA_GLADE
		_build_stage_for_area(AREA_GLADE)
		_refresh_title_area_label()
		reset_armed = false
		reset_btn.text = "Save reset — fresh start"
		_refresh_title_save_label()
		_sfx("ui_back", -4.0))
	vb.add_child(reset_btn)
	var ver := Label.new()
	ver.text = "Prototype v7 — Chapter 2 · crafting · Ember Fox"
	ver.add_theme_font_size_override("font_size", 30)
	ver.add_theme_color_override("font_color", Color(0.75, 0.78, 0.8))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ver)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.09, 0.07, 0.94)
	psb.set_corner_radius_all(20)
	psb.content_margin_left = 28
	psb.content_margin_right = 28
	psb.content_margin_top = 24
	psb.content_margin_bottom = 24
	psb.shadow_size = 10
	psb.shadow_color = Color(0, 0, 0, 0.55)
	psb.shadow_offset = Vector2(0, 4)
	title_panel.add_theme_stylebox_override("panel", psb)
	title_panel.add_child(vb)
	ui_layer.add_child(title_panel)
	a11y.apply_to_control_tree(title_panel)
	_set_buttons_enabled(false)


func _refresh_title_area_label() -> void:
	if _title_area_label:
		_title_area_label.text = "Area: " + _area_display_name(title_area)


func _refresh_a11y_buttons() -> void:
	if _a11y_btns.has("contrast"):
		(_a11y_btns["contrast"] as Button).text = "Contrast: %s" % ("High" if a11y.high_contrast else "Normal")
	if _a11y_btns.has("text"):
		(_a11y_btns["text"] as Button).text = "Text: %s" % ("Large" if a11y.text_size == "large" else "Normal")
	if _a11y_btns.has("flash"):
		(_a11y_btns["flash"] as Button).text = "Flash: %s" % ("Reduced" if a11y.reduce_flash else "Full")


func _refresh_title_save_label() -> void:
	if _title_save_label == null:
		return
	if save_loaded or GameLogic.has_save():
		_title_save_label.text = "Saved hero: Lv %d · Gold %d · Gems %d · Potions %d" % [logic.hero_level(), logic.hero_gold(), logic.hero_gems(), logic.hero_potions()]
	else:
		_title_save_label.text = "New hero — progress saves after each battle"


func _begin_from_title(variant: String = "") -> void:
	if variant == "":
		variant = stage_area
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if title_glow_tween:
		title_glow_tween.kill()
	var logic_area := _logic_area_for_variant(variant)
	var fresh_opening := not save_loaded and logic_area == AREA_GLADE and logic.hero_level() == 1 and int(logic.hero.get("total_victories", 0)) == 0
	if variant != stage_area:
		_build_stage_for_area(variant)
	if fresh_opening:
		# Keep the hard-coded opening slime (Kotlin parity).
		logic.current_area = AREA_GLADE
	else:
		logic.stage_area_battle(logic_area)
	_refresh_top_bar()
	_new_battle()
	_show_area_banner(variant)


func _set_buttons_enabled(on: bool) -> void:
	buttons_locked = not on
	for k in buttons:
		(buttons[k] as Button).disabled = not on
	if on and buttons.has("attack"):
		(buttons["attack"] as Button).grab_focus()
	if on and logic:
		_update_cooldown_ui("quick", logic.quick_cooldown(), 2, logic.can_use_quick_strike())
		_update_cooldown_ui("fireburst", logic.fireburst_cooldown(), 3, logic.can_use_fireburst())
		_update_cooldown_ui("evade", logic.evade_cooldown(), 3, logic.can_use_evade())
		_update_cooldown_ui("potion", 0 if logic.can_use_potion() else 1, 1, logic.can_use_potion())

# ---------------------------------------------------------------- battle flow
## v7: spawn/refresh the Ember Fox companion beside the hero.
## v7: crafted armor tints the hero cape (tier color from CraftingV7).
func _apply_armor_tint() -> void:
	var tier := int(crafting_state.get("armor_tier", 0))
	if tier <= 0:
		return
	var tint := CraftingV7.armor_tint(tier)
	for cloth in [hero_cape_cloth, hero_cape]:
		if cloth and is_instance_valid(cloth):
			var m := _mat(tint, 0.85)
			m.emission_enabled = true
			m.emission = tint
			m.emission_energy_multiplier = 0.35
			(cloth as MeshInstance3D).material_override = m


func _spawn_companion() -> void:
	if companion_node and is_instance_valid(companion_node):
		companion_node.queue_free()
		companion_node = null
	if not bool(companion_state.get("unlocked", false)):
		return
	companion_node = _spawn_character("res://assets/wolf.glb", hero_home + Vector3(0.95, 0.0, 0.75), 0.7, false, "ember_fox")
	companion_anim = _find_anim_player(companion_node)
	if companion_anim:
		_play_anim(companion_anim, ["idle", "Idle", "stand"])
	a11y.apply_outlines(companion_node, a11y.high_contrast)


func _new_battle(boss: bool = false, staged: bool = false) -> void:
	boss_mode = boss
	boss_enraged_visual = false
	_kill_idles()
	warden_rune = null
	warden_orb = null
	warden_core = null
	# Clear any lineup leftovers and restore battle camera.
	for n in lineup_nodes:
		if n != hero_node and is_instance_valid(n):
			n.queue_free()
	lineup_nodes.clear()
	cam_base_pos = Vector3(0.0, 2.2, 7.8) if _landscape else Vector3(0.0, 2.55, 9.6)
	cam_look = Vector3(0.0, 0.8, 0.0) if _landscape else Vector3(0.0, 0.15, 0.0)
	if camera:
		camera.fov = 48.0
	if hero_inst:
		hero_inst.rotation.y = deg_to_rad(HERO_FACE_DEG)
	if enemy_node:
		enemy_node.queue_free()
	hero_node.position = hero_home
	hero_node.rotation = Vector3.ZERO
	hero_node.scale = Vector3.ONE
	if not boss and not staged:
		logic.start_battle()
	prog.apply_battle_buffs()
	battle_started = true
	if ui_layer:
		ui_layer.visible = true
	if enemy_plate:
		enemy_plate.visible = true
		enemy_hp_holder.visible = true
		enemy_hp_text.visible = true
	combo = 0
	_battle_flawless = true
	_crits_this_battle = 0
	_potions_this_battle = 0
	_drop_note = ""
	# v7: companion passives + revive feather readiness.
	logic.companion_heal = CompanionV7.heal_per_turn(companion_state)
	logic.revive_available = int(crafting_state.get("revive_feathers", 0)) > 0
	_spawn_companion()
	if combo_tracker:
		combo_tracker.reset_all()
	_update_combo_label()
	_last_enemy_id = logic.current_enemy_id()
	var ename: String = logic.enemy_name()
	var eid: String = logic.current_enemy_id()
	var path: String = _enemy_asset(eid)
	var h: float = ENEMY_HEIGHTS.get(eid, 1.2)
	enemy_node = _spawn_character(path, ENEMY_POS + Vector3(3.2, 0, 0), h, false, eid)
	enemy_inst = enemy_node.get_child(0) as Node3D
	enemy_anim = _find_anim_player(enemy_node)
	a11y.apply_outlines(enemy_node, a11y.high_contrast)
	_start_idle(hero_node, hero_anim, true)
	_start_idle(enemy_node, enemy_anim, false)
	if eid in ["moss_slime", "frost_slime"]:
		_start_slime_squash()
	if music_v5:
		music_v5.crossfade_for_area(stage_area, boss)
	else:
		_play_music("music_cavern" if stage_area == AREA_CAVES else "music_battle", -13.0)
	_sfx(_enemy_attack_sfx(eid), -10.0, 0.75)
	banner_label.text = ""
	next_button.visible = false
	if result_panel:
		result_panel.visible = false
	_refresh_ui(true)
	_set_buttons_enabled(false)
	if boss:
		await _boss_intro(ename)
	else:
		# Enemy intro: hop/slide in + name banner.
		_show_turn("%s  Lv %d" % [ename, _enemy_level()])
		var tw := create_tween()
		tw.tween_property(enemy_node, "position:x", ENEMY_POS.x, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(enemy_node, "position:y", 0.55, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(enemy_node, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		await tw.finished
		_burst_at(dust_particles, ENEMY_POS + Vector3(0, 0.12, 0))
		shake_amp = 0.03 * a11y.shake_scale()
	_show_turn(_tr("your_turn"))
	_set_buttons_enabled(true)
	_maybe_start_tutorial()


## Boss intro: camera sweep from close-up, boss banner, ground shake.
func _boss_intro(ename: String) -> void:
	_sfx("explosion", -6.0, 0.6)
	banner_label.text = "⚔ BOSS ⚔"
	_show_turn("%s  Lv %d" % [ename, _enemy_level()])
	# v5: boss taunt in the battle log.
	var taunt := StoryV5.boss_taunt(StoryV5.boss_kind_id(logic.bosses_defeated, _prog_id(logic.current_area)), logic.bosses_defeated)
	if taunt != "":
		logic.push_log("%s: \"%s\"" % [ename, taunt])
	var home_cam := cam_base_pos
	cam_base_pos = Vector3(2.6, 1.5, 4.6)
	cam_look = Vector3(1.2, 1.6, 0.0)
	enemy_node.position = ENEMY_POS + Vector3(0, 1.4, 0)
	var tw := create_tween()
	tw.tween_property(enemy_node, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_burst_at(dust_particles, ENEMY_POS + Vector3(0, 0.15, 0))
	_burst_at(burst_particles, ENEMY_POS + Vector3(0, 1.2, 0))
	shake_amp = 0.09 * a11y.shake_scale()
	_sfx("golem_slam", -4.0, 0.8)
	var tw2 := create_tween()
	tw2.tween_property(self, "cam_base_pos", home_cam, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw2.parallel().tween_property(self, "cam_look", Vector3(0.0, 0.8, 0.0) if _landscape else Vector3(0.0, 0.15, 0.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tw2.finished
	banner_label.text = ""


## Challenge the current area's boss (victory panel / map / capture hook).
func _start_boss_battle() -> void:
	if busy:
		return
	if not logic.battle_over():
		if battle_started:
			_show_turn("Finish this battle first!")
			return
		logic.set("_battle_over", true) # title state: no battle begun yet
	var events: Array = logic.challenge_boss()
	for ev in events:
		if String(ev.get("kind", "")) == "rejected" or String(ev.get("type", "")) == "rejected":
			_show_turn(String(ev.get("message", "Boss unavailable.")))
			_sfx("ui_back", -5.0)
			return
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if title_glow_tween:
		title_glow_tween.kill()
	_hide_screens()
	_new_battle(true)

func _enemy_level() -> int:
	if logic.enemy.has("level"):
		return int(logic.enemy["level"])
	return logic.hero_level()

func _refresh_ui(reset_ghost: bool = false) -> void:
	enemy_name_label.text = "%s   Lv %d" % [logic.enemy_name(), _enemy_level()]
	if medallion_label:
		medallion_label.text = logic.enemy_name().substr(0, 1)
	if reset_ghost:
		enemy_hp_ghost.value = logic.enemy_hp()
		hero_hp_ghost.value = logic.hero_hp()
	_set_hp(enemy_hp_bar, enemy_hp_ghost, logic.enemy_hp(), logic.enemy_max_hp())
	if boss_mode:
		enemy_hp_text.text = "BOSS HP  %d / %d%s" % [logic.enemy_hp(), logic.enemy_max_hp(), "   · PHASE 2" if logic.is_boss_enraged() else ""]
	else:
		enemy_hp_text.text = "Enemy HP  %d / %d" % [logic.enemy_hp(), logic.enemy_max_hp()]
	_set_hp(hero_hp_bar, hero_hp_ghost, logic.hero_hp(), logic.hero_max_hp())
	hero_hp_text.text = "%s  Lv %d   HP %d / %d\nPotions %d   Elixirs %d   Greater %d   Feathers %d" % [String(logic.hero.get("name", "Ash the Wanderer")), logic.hero_level(), logic.hero_hp(), logic.hero_max_hp(), logic.hero_potions(), int(logic.hero.get("elixirs", 0)), int(crafting_state.get("greater_potions", 0)), int(crafting_state.get("revive_feathers", 0))]
	if xp_bar:
		var xp := prog.xp_progress(logic.hero)
		xp_bar.value = float(xp.get("fraction", 0.0)) * 100.0
		xp_text.text = "XP %d / %d" % [int(xp.get("xp", 0)), int(xp.get("xp_to_next", 40))]
	if inv_strip and inv_strip.has_method("refresh_counts"):
		inv_strip.refresh_counts(logic.hero)
	var gp_btn2 := ui_root.find_child("GreaterPotionBtn", true, false) as Button
	if gp_btn2:
		var gp_count := int(crafting_state.get("greater_potions", 0))
		gp_btn2.text = "%s ×%d (+90 HP)" % [_tr("greater_potion"), gp_count]
		gp_btn2.disabled = gp_count <= 0 or logic.hero_hp() >= logic.hero_max_hp() or logic.battle_over() or buttons_locked
	var fl := ui_root.find_child("FeatherLabel", true, false) as Label
	if fl:
		fl.text = "🪶 ×%d" % int(crafting_state.get("revive_feathers", 0)) if int(crafting_state.get("revive_feathers", 0)) > 0 else ""
	gold_label.text = "● %s %d    ◆ %s %d" % [_tr("gold"), logic.hero_gold(), _tr("gems"), logic.hero_gems()]
	var lines := logic.battle_log()
	var tail: Array = lines.slice(maxi(0, lines.size() - 3))
	var bb := ""
	var num_re := RegEx.new()
	num_re.compile("(\\d+)")
	for i in tail.size():
		var a := 0.45 + 0.55 * float(i + 1) / float(maxi(1, tail.size()))
		var line := String(tail[i])
		var newest := i == tail.size() - 1
		if newest:
			var num_color := "#ffb347" if not line.contains("heal") and not line.contains("restore") else "#7dff8a"
			line = num_re.sub(line, "[color=%s]$1[/color]" % num_color, true)
		bb += "[color=#ffffff%02x]%s[/color]\n" % [int(a * 255.0), line]
	log_label.text = bb
	var pv_atk := UxV6.damage_preview("attack", logic.hero, logic.enemy, logic.critical_chance, logic.hero_chill_turns, logic.hero_shock_turns, logic.mode_crit_mult)
	var pv_qk := UxV6.damage_preview("quick", logic.hero, logic.enemy, logic.critical_chance, logic.hero_chill_turns, logic.hero_shock_turns, logic.mode_crit_mult)
	var pv_fb := UxV6.damage_preview("fireburst", logic.hero, logic.enemy, logic.critical_chance, logic.hero_chill_turns, logic.hero_shock_turns, logic.mode_crit_mult)
	var pv_pot := UxV6.damage_preview("potion", logic.hero, logic.enemy, logic.critical_chance, logic.hero_chill_turns, logic.hero_shock_turns, logic.mode_crit_mult)
	(buttons["attack"] as Button).text = "%s\n%d dmg" % [_tr("attack"), int(pv_atk["base"])]
	(buttons["quick"] as Button).text = "%s\n%d dmg" % [_tr("quick_strike"), int(pv_qk["base"])] + _cd_suffix(logic.quick_cooldown())
	(buttons["fireburst"] as Button).text = "%s\n%d dmg" % [_tr("fireburst"), int(pv_fb["base"])] + _cd_suffix(logic.fireburst_cooldown())
	(buttons["evade"] as Button).text = _tr("evasive_roll") + _cd_suffix(logic.evade_cooldown())
	(buttons["defend"] as Button).text = _tr("defend")
	if int(pv_pot["base"]) > 0:
		(buttons["potion"] as Button).text = "%s (%d)\n+%d HP" % [_tr("potion"), logic.hero_potions(), int(pv_pot["base"])]
	elif logic.hero_potions() > 0:
		(buttons["potion"] as Button).text = "%s (%d)\n%s" % [_tr("potion"), logic.hero_potions(), _tr("hp_full")]
	else:
		(buttons["potion"] as Button).text = "%s (0)\n%s" % [_tr("potion"), _tr("none_left")]
	# v6: intent telegraph + status chips.
	if intent_label:
		var intent := UxV6.enemy_intent(logic.enemy, logic.hero, logic.enemy_turn_count, logic.enemy_burn_turns)
		var sev := int(intent.get("severity", 0))
		intent_label.text = ("! " if sev >= 2 else "") + String(intent.get("text", ""))
		intent_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if sev >= 2 else (Color(1.0, 0.85, 0.35) if sev == 1 else Color(0.75, 0.88, 1.0)))
		intent_label.visible = battle_started and not logic.battle_over()
	if status_row:
		for c in status_row.get_children():
			c.queue_free()
		var nova_next := bool(logic.enemy.get("is_boss", false)) and (logic.enemy_turn_count + 1) % GameLogic.BOSS_NOVA_PERIOD == 0
		for chip in UxV6.status_chips(logic.enemy_burn_turns, logic.hero_chill_turns, logic.hero_shock_turns, logic.is_boss_enraged(), nova_next):
			var pc := PanelContainer.new()
			var csb := StyleBoxFlat.new()
			csb.bg_color = Color(0.05, 0.08, 0.07, 0.95)
			csb.border_color = chip["color"]
			csb.set_border_width_all(3)
			csb.set_corner_radius_all(12)
			csb.content_margin_left = 16
			csb.content_margin_right = 16
			csb.content_margin_top = 8
			csb.content_margin_bottom = 8
			pc.add_theme_stylebox_override("panel", csb)
			var cl := Label.new()
			cl.text = String(chip["text"])
			cl.add_theme_font_size_override("font_size", 32)
			cl.add_theme_color_override("font_color", chip["color"])
			pc.add_child(cl)
			status_row.add_child(pc)
		status_row.visible = status_row.get_child_count() > 0
	_refresh_breadcrumbs()
	_refresh_screen_breadcrumbs()
	_update_cooldown_ui("quick", logic.quick_cooldown(), 2, logic.can_use_quick_strike())
	_update_cooldown_ui("fireburst", logic.fireburst_cooldown(), 3, logic.can_use_fireburst())
	_update_cooldown_ui("evade", logic.evade_cooldown(), 3, logic.can_use_evade())
	_update_cooldown_ui("potion", 0 if logic.can_use_potion() else 1, 1, logic.can_use_potion())
	# v7 bug fix: Daily modifiers disable blocked buttons outright;
	# outside a blocking modifier the buttons always re-enable.
	if not buttons_locked:
		var dmod := String(daily_run.get("modifier", "")) if active_mode == "daily" else ""
		(buttons["defend"] as Button).disabled = active_mode == "daily" and not ModesV5.modifier_allows_defend(dmod)
	if active_mode == "daily" and not buttons_locked:
		var mod := String(daily_run.get("modifier", ""))
		if not ModesV5.modifier_allows_potion(mod):
			(buttons["potion"] as Button).disabled = true
			(buttons["potion"] as Button).text = _tr("potion") + "\n" + _tr("blocked")
		if not ModesV5.modifier_allows_defend(mod):
			(buttons["defend"] as Button).disabled = true
			(buttons["defend"] as Button).text = _tr("defend") + "\n" + _tr("blocked")

func _update_cooldown_ui(key: String, cd: int, cd_max: int, usable: bool) -> void:
	var b := buttons.get(key) as Button
	var veil := cd_overlays.get(key) as ColorRect
	if b == null or veil == null:
		return
	if not buttons_locked:
		b.disabled = not usable
	var frac := clampf(float(cd - 1) / float(maxi(1, cd_max - 1)), 0.0, 1.0) if cd > 1 else (0.0 if usable else 1.0)
	veil.offset_top = -frac * b.size.y

func _cd_suffix(cd: int) -> String:
	return " (%d)" % (cd - 1) if cd > 1 else ""

func _area_display_name(variant: String) -> String:
	match variant:
		AREA_CAVES:
			return "Whispering Caves"
		AREA_FROST:
			return "Frost Hollow"
		AREA_RIDGE:
			return "Ember Peak"
		AREA_CITADEL:
			return "Obsidian Citadel"
		"harbor":
			return "Sunken Harbor"
		"library":
			return "Ashen Library"
		"summit":
			return "Starfall Summit"
		"glade_night":
			return "Night Glade"
	return "Ashen Glade"


func _refresh_top_bar() -> void:
	if _area_button:
		_area_button.text = "Area: " + _area_display_name(stage_area)
	if _speed_button:
		_speed_button.text = "Speed %dx" % int(speed_mult)
	if _sound_button:
		_sound_button.text = "Sound OFF" if muted else "Sound ON"


## v4: the top-bar Area button opens the world map.
func _cycle_area(btn: Button) -> void:
	if busy:
		return
	_show_map()


func _enter_area_variant(variant: String) -> void:
	var logic_area := _logic_area_for_variant(variant)
	if variant != "glade_night" and not prog.is_unlocked(_prog_id(logic_area)):
		_show_turn("%s is locked — defeat the previous boss!" % _area_display_name(variant))
		_sfx("ui_back", -5.0)
		return
	_exit_mode()
	_fade_to(func() -> void:
		_build_stage_for_area(variant)
		logic.stage_area_battle(logic_area)
		_save_progress()
		_refresh_top_bar()
		_new_battle()
		_show_area_banner(variant))


## Fade to black, run action, fade back (v4 transitions).
func _fade_to(action: Callable) -> void:
	if fade_rect == null:
		action.call()
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.18)
	tw.tween_callback(action)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.22)


## Elixir from the inventory strip (does not consume the turn — v4 prototype).
## v7: Greater Potion (crafted, +90 HP). Free action like the elixir.
func _use_greater_potion() -> void:
	if busy or logic.battle_over():
		return
	var r := CraftingV7.use_greater_potion(crafting_state, logic.hero)
	if bool(r.get("ok", false)):
		_sfx("potion", -3.0)
		_sfx("heal", -5.0)
		_burst_at(heal_particles, hero_home + Vector3(0, 1.2, 0))
		_float_text("+%d" % int(r.get("healed", 0)), hero_home + Vector3(0, 2.2, 0), Color(0.5, 1.0, 0.6))
		logic.push_log("You drink a Greater Potion and restore %d HP." % int(r.get("healed", 0)))
		_save_progress()
	else:
		_sfx("ui_back", -5.0)
	_refresh_ui()


func _use_elixir() -> void:
	if busy or not battle_started or logic.battle_over():
		return
	var r := prog.use_elixir()
	if not bool(r.get("ok", false)):
		_show_turn(String(r.get("message", "No elixir.")))
		_sfx("ui_back", -5.0)
		return
	_sfx("potion", -3.0)
	_sfx("heal", -5.0)
	_burst_at(heal_particles, hero_home + Vector3(0, 1.2, 0))
	_float_text("+%d" % int(r.get("healed", 0)), hero_home + Vector3(0, 2.2, 0), Color(0.5, 1.0, 0.6))
	_refresh_ui()
	_save_progress()


func _on_next() -> void:
	_sfx("ui_confirm", -5.0)
	if result_panel:
		result_panel.visible = false
	if active_mode != "":
		_mode_next()
		return
	logic.start_next()
	_new_battle()


# ---------------------------------------------------------------- v4 screens
func _hide_screens() -> void:
	for s in [map_screen, shop_screen, hero_screen, quest_panel, modes_panel, custom_panel, story_panel, ending_panel]:
		if s and is_instance_valid(s):
			s.visible = false
			if s.has_meta("dim"):
				(s.get_meta("dim") as Control).visible = false
	if settings_panel and is_instance_valid(settings_panel):
		settings_panel.visible = false
	if levelup_panel and is_instance_valid(levelup_panel):
		levelup_panel.visible = false


func _show_map() -> void:
	if map_screen == null:
		map_screen = MapScreen.new()
		map_screen.build(_prog_state())
		map_screen.area_chosen.connect(func(area_id: String) -> void:
			_sfx("ui_confirm", -5.0)
			map_screen.visible = false
			_enter_area_variant(_logic_id(area_id)))
		map_screen.closed.connect(func() -> void:
			map_screen.visible = false
			_sfx("ui_back", -5.0)
			_music_for_context())
		map_screen.allocate_requested.connect(_on_allocate)
		map_screen.levelup_closed.connect(func() -> void:
			if levelup_panel:
				levelup_panel.visible = false
			_sfx("ui_back", -5.0))
		ui_layer.add_child(map_screen)
		a11y.apply_to_control_tree(map_screen)
	else:
		map_screen.refresh(_prog_state())
	map_screen.visible = true
	_show_panel_fx(map_screen)
	_sfx("click", -5.0)
	if music_v5:
		music_v5.play_map()
	_attach_breadcrumb(map_screen)
	_mark_visited("map")


func _show_shop() -> void:
	if shop_screen == null:
		shop_screen = ShopScreen.new()
		shop_screen.build(_prog_state())
		shop_screen.buy_requested.connect(func(item: String) -> void:
			var r := prog.buy(item)
			shop_screen.notify_purchase_result(item, r, _prog_state())
			if bool(r.get("ok", false)):
				_sfx("coin", -4.0)
				_refresh_crit()
				_save_progress()
				_refresh_ui()
			else:
				_sfx("ui_back", -5.0))
		shop_screen.sell_requested.connect(func(item: String) -> void:
			var r := prog.sell(item)
			shop_screen.notify_purchase_result(item, r, _prog_state())
			if bool(r.get("ok", false)):
				_sfx("coin", -4.0)
				_save_progress()
				_refresh_ui()
			else:
				_sfx("ui_back", -5.0))
		shop_screen.closed.connect(func() -> void:
			shop_screen.visible = false
			_sfx("ui_back", -5.0))
		ui_layer.add_child(shop_screen)
		a11y.apply_to_control_tree(shop_screen)
	else:
		shop_screen.refresh(_prog_state())
	shop_screen.visible = true
	_show_panel_fx(shop_screen)
	_sfx("click", -5.0)
	_attach_breadcrumb(shop_screen)
	_mark_visited("shop")
	# v5: rotating area-aware merchant greeting.
	story_state = StoryV5.note_shop_visit(story_state)
	shop_screen.show_message("Merchant: \"%s\"" % StoryV5.merchant_line(_prog_id(logic.current_area), int(story_state.get("shop_visits", 1))))
	_save_progress()


func _show_hero() -> void:
	if hero_screen == null:
		hero_screen = HeroScreen.new()
		hero_screen.build(_prog_state())
		hero_screen.closed.connect(func() -> void:
			hero_screen.visible = false
			_sfx("ui_back", -5.0))
		ui_layer.add_child(hero_screen)
		a11y.apply_to_control_tree(hero_screen)
	else:
		hero_screen.refresh(_prog_state())
	hero_screen.visible = true
	_show_panel_fx(hero_screen)
	_sfx("click", -5.0)
	_attach_breadcrumb(hero_screen)
	_mark_visited("hero")


func _on_allocate(stat: String) -> void:
	var r := prog.allocate(stat)
	if bool(r.get("ok", false)):
		_sfx("levelup", -5.0)
		if stat == "crit":
			_refresh_crit()
		_save_progress()
		_refresh_ui()
	else:
		_sfx("ui_back", -5.0)
	if map_screen and levelup_panel:
		map_screen.refresh_levelup(prog.unspent_points, logic.hero, prog.state_dict())
	if prog.unspent_points <= 0 and levelup_panel:
		levelup_panel.visible = false


func _show_levelup_panel() -> void:
	if prog.unspent_points <= 0:
		return
	if map_screen == null:
		_show_map()
		map_screen.visible = false
	if levelup_panel == null or not is_instance_valid(levelup_panel):
		levelup_panel = map_screen.build_levelup_panel(prog.unspent_points, logic.hero, prog.state_dict())
		levelup_panel.anchor_left = 0.5
		levelup_panel.anchor_right = 0.5
		levelup_panel.anchor_top = 0.5
		levelup_panel.anchor_bottom = 0.5
		levelup_panel.offset_left = -470
		levelup_panel.offset_right = 470
		levelup_panel.offset_top = -560
		levelup_panel.offset_bottom = 560
		ui_layer.add_child(levelup_panel)
		a11y.apply_to_control_tree(levelup_panel)
	else:
		map_screen.refresh_levelup(prog.unspent_points, logic.hero, prog.state_dict())
	levelup_panel.visible = true
	_show_panel_fx(levelup_panel)


## Victory tally / defeat retry panel (v4).
func _show_result_panel(boss_result: Dictionary = {}) -> void:
	if result_panel == null:
		result_panel = PanelContainer.new()
		result_panel.anchor_left = 0.5
		result_panel.anchor_right = 0.5
		result_panel.anchor_top = 0.5
		result_panel.anchor_bottom = 0.5
		result_panel.set_meta("v7_max_w", 920.0)
		result_panel.set_meta("v7_max_h", 1360.0)
		_clamp_centered(result_panel, 920.0, 1360.0)
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.05, 0.08, 0.1, 0.96)
		psb.border_color = Color(1.0, 0.75, 0.3)
		psb.set_border_width_all(3)
		psb.set_corner_radius_all(20)
		psb.shadow_size = 10
		psb.shadow_color = Color(0, 0, 0, 0.55)
		result_panel.add_theme_stylebox_override("panel", psb)
		ui_layer.add_child(result_panel)
	for c in result_panel.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	result_panel.add_child(vb)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 68)
	if logic.victory():
		title.text = "VICTORY!"
		title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	else:
		title.text = "DEFEATED"
		title.add_theme_color_override("font_color", Color(0.95, 0.4, 0.35))
	vb.add_child(title)
	# v5: flavor line + quest/mode notes.
	var flavor := Label.new()
	flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.add_theme_font_size_override("font_size", 34)
	flavor.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85))
	flavor.text = StoryV5.victory_line(int(story_state.get("battles", 0))) if logic.victory() else StoryV5.defeat_line(int(story_state.get("battles", 0)))
	vb.add_child(flavor)
	for note in _quest_notes:
		var nl := Label.new()
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_font_size_override("font_size", 34)
		nl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
		nl.text = String(note)
		vb.add_child(nl)
	if _drop_note != "":
		var dl := Label.new()
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 36)
		dl.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
		dl.text = _drop_note
		vb.add_child(dl)
	if _mode_note != "":
		var ml := Label.new()
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.add_theme_font_size_override("font_size", 36)
		ml.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		ml.text = _mode_note
		vb.add_child(ml)
	if logic.victory():
		var gold_gain := logic.hero_gold() - _pre_gold
		var gem_gain := logic.hero_gems() - _pre_gems
		var gold_lab := Label.new()
		gold_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gold_lab.add_theme_font_size_override("font_size", 46)
		gold_lab.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		vb.add_child(gold_lab)
		BattleFx.count_up_label(gold_lab, _pre_gold, logic.hero_gold(), 0.8, "● Gold ")
		var gain_lab := Label.new()
		gain_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gain_lab.add_theme_font_size_override("font_size", 38)
		gain_lab.text = "+%d gold   +%d gems%s" % [gold_gain, gem_gain, "   LEVEL UP!" if logic.hero_level() > _pre_level else ""]
		vb.add_child(gain_lab)
		if bool(boss_result.get("first_clear", false)):
			var charm_lab := Label.new()
			charm_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			charm_lab.add_theme_font_size_override("font_size", 40)
			charm_lab.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
			charm_lab.text = "★ First clear! %s ★\n%s" % [String(boss_result.get("charm_name", "")), String(boss_result.get("message", ""))]
			charm_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(charm_lab)
			_sfx("levelup", -3.0)
		elif boss_mode and String(boss_result.get("message", "")) != "":
			var msg_lab := Label.new()
			msg_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			msg_lab.add_theme_font_size_override("font_size", 34)
			msg_lab.text = String(boss_result.get("message", ""))
			msg_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(msg_lab)
	else:
		var sub := Label.new()
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 36)
		sub.text = "The embers dim… rest and try again."
		vb.add_child(sub)
	var btn_grid := GridContainer.new()
	btn_grid.columns = 2
	btn_grid.add_theme_constant_override("h_separation", 16)
	btn_grid.add_theme_constant_override("v_separation", 16)
	var mk_btn := func(text: String, color: Color, fn: Callable, primary: bool = false) -> Button:
		var b := Button.new()
		b.text = text
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_btn(b, color)
		b.pressed.connect(fn)
		if primary:
			vb.add_child(b)
		else:
			btn_grid.add_child(b)
		return b
	if active_mode != "":
		if _mode_run_active():
			mk_btn.call(_mode_next_label(), UxV6.COL_PRIMARY, _on_next, true)
		mk_btn.call("End Run", Color(0.35, 0.2, 0.14), func() -> void:
			result_panel.visible = false
			_exit_mode()
			_show_modes())
	elif logic.victory():
		mk_btn.call("Next Foe", UxV6.COL_PRIMARY, _on_next, true)
		if int(logic.hero.get("total_victories", 0)) >= 3:
			mk_btn.call("Challenge Boss", Color(0.48, 0.22, 0.55), func() -> void:
				_sfx("ui_confirm", -4.0)
				_start_boss_battle())
	else:
		mk_btn.call("Rest and Retry", UxV6.COL_PRIMARY, _on_next, true)
	if StoryV5.is_finale_complete(story_state) and not bool(story_state.get("ending_seen", false)):
		mk_btn.call("The Ending", Color(0.65, 0.5, 0.1), func() -> void:
			result_panel.visible = false
			_show_ending())
	if StoryV5.is_chapter2_complete(story_state) and not bool(story_state.get("chapter2_ending_seen", false)):
		mk_btn.call("Chapter 2 Ending", Color(0.65, 0.5, 0.1), func() -> void:
			result_panel.visible = false
			_show_chapter2_ending())
	mk_btn.call(_tr("crafting"), Color(0.55, 0.35, 0.12), func() -> void:
		_show_crafting())
	mk_btn.call(_tr("achievements"), Color(0.4, 0.3, 0.55), func() -> void:
		_show_achievements())
	mk_btn.call("World Map", Color(0.22, 0.38, 0.72), func() -> void:
		result_panel.visible = false
		_show_map())
	mk_btn.call("Shop", Color(0.2, 0.5, 0.32), func() -> void:
		_show_shop())
	if prog.unspent_points > 0:
		mk_btn.call("Level Up! (%d pts)" % prog.unspent_points, Color(0.65, 0.5, 0.1), func() -> void:
			_show_levelup_panel())
	vb.add_child(btn_grid)
	# v6: quest-complete + unlock toasts.
	for note in _quest_notes:
		if String(note).begins_with("Quest complete"):
			_toast(String(note), Color(0.6, 1.0, 0.75))
	if String(boss_result.get("unlocked", "")) != "":
		_toast("New area unlocked: %s!" % Progression.area_name(String(boss_result["unlocked"])), Color(1.0, 0.85, 0.35))
		if String(boss_result["unlocked"]) == "harbor" and StoryV5.should_show_chapter2_intro(story_state):
			mk_btn.call("Chapter 2: The Shattered Crown", Color(0.65, 0.5, 0.1), func() -> void:
				result_panel.visible = false
				_show_chapter2_intro())
	result_panel.visible = true
	_show_panel_fx(result_panel)
	a11y.apply_to_control_tree(result_panel)

func _on_action(key: String) -> void:
	if busy:
		return
	if tutorial and tutorial.active:
		if tutorial.on_action(key):
			_refresh_tutorial()
	busy = true
	_set_buttons_enabled(false)
	_pre_gold = logic.hero_gold()
	_pre_gems = logic.hero_gems()
	_pre_xp = int(logic.hero.get("xp", 0))
	_pre_level = logic.hero_level()
	var events: Array = logic.act(key)
	var saw_enemy := false
	for ev in events:
		var kind: String = ev.get("kind", "")
		if kind.begins_with("enemy") and not saw_enemy:
			saw_enemy = true
			_show_turn("Enemy turn")
		await _play_event(ev)
		_refresh_ui()
	if logic.battle_over():
		prog.clear_battle_buffs()
		var boss_result: Dictionary = {}
		if logic.victory() and boss_mode and active_mode == "":
			boss_result = prog.on_boss_victory(_prog_id(logic.current_area))
			_refresh_crit()
		_on_battle_finished()
		_save_progress()
		_show_result_panel(boss_result)
	else:
		_show_turn(_tr("your_turn"))
		_set_buttons_enabled(true)
	busy = false

func _play_event(ev: Dictionary) -> void:
	var kind: String = ev.get("kind", "")
	match kind:
		"hero_strike":
			if bool(ev.get("critical", false)):
				_crits_this_battle += 1
			await _anim_strike(hero_node, enemy_node, enemy_home, ev)
			_mode_crit_heal(ev)
		"hero_fireburst":
			if bool(ev.get("critical", false)):
				_crits_this_battle += 1
			await _anim_fireburst(ev)
			_mode_crit_heal(ev)
		"hero_evade":
			await _anim_evade()
		"hero_defend":
			await _anim_defend()
		"hero_potion":
			_potions_this_battle += 1
			_sfx("potion", -3.0)
			_sfx("heal", -5.0)
			_play_anim(hero_anim, ["use_item", "interact", "pickup"])
			var ptw := create_tween()
			ptw.tween_property(hero_node, "position:y", 0.22, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ptw.tween_property(hero_node, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			_burst_at(heal_particles, hero_home + Vector3(0, 1.2, 0))
			_float_text("+%d" % int(ev.get("healed", 0)), hero_home + Vector3(0, 2.2, 0), Color(0.5, 1.0, 0.6))
			await get_tree().create_timer(0.55).timeout
		"enemy_strike":
			if int(ev.get("damage", 0)) > 0:
				_battle_flawless = false
			await _anim_strike(enemy_node, hero_node, hero_home, ev)
		"companion_heal":
			_sfx("heal", -6.0)
			_float_text("+%d" % int(ev.get("healed", 0)), hero_home + Vector3(0, 2.2, 0), Color(0.5, 1.0, 0.6))
			if companion_node and is_instance_valid(companion_node):
				_burst_at(heal_particles, companion_node.position + Vector3(0, 0.5, 0))
			await get_tree().create_timer(0.4).timeout
		"revived":
			crafting_state["revive_feathers"] = maxi(0, int(crafting_state.get("revive_feathers", 0)) - 1)
			_record_achievement({"type": "revive"})
			_sfx("levelup", -3.0)
			banner_label.text = "REVIVED!"
			_float_text("Revive Feather!", hero_home + Vector3(0, 2.6, 0), Color(1.0, 0.85, 0.35), true)
			_burst_at(confetti_particles, hero_home + Vector3(0, 2.0, 0))
			await get_tree().create_timer(0.7).timeout
			banner_label.text = ""
		"enemy_miss":
			_sfx("evade", -6.0, 1.15)
			_float_text("MISS", hero_home + Vector3(0, 2.2, 0), Color(0.85, 0.9, 1.0))
			await get_tree().create_timer(0.45).timeout
		"burn_tick":
			_sfx("explosion", -10.0, 1.3)
			_burst_at(burst_particles, enemy_home + Vector3(0, 1.0, 0))
			_float_text("-%d burn" % int(ev.get("damage", 0)), enemy_home + Vector3(0, 2.0, 0), Color(1.0, 0.55, 0.2))
			await get_tree().create_timer(0.5).timeout
		"enemy_died":
			_sfx(_enemy_death_sfx(logic.current_enemy_id()), -3.0)
			if boss_mode:
				# Boss death cinematic: slow-mo + double burst.
				Engine.time_scale = 0.35
				_burst_at(burst_particles, enemy_home + Vector3(0, 1.6, 0))
				_burst_at(confetti_particles, enemy_home + Vector3(0, 2.2, 0))
				await _anim_death(enemy_node, enemy_anim, logic.current_enemy_id())
				await get_tree().create_timer(0.7, true, false, true).timeout
				Engine.time_scale = speed_mult
				shake_amp = 0.06 * a11y.shake_scale()
			else:
				await _anim_death(enemy_node, enemy_anim, logic.current_enemy_id())
			_duck_music_for_jingle()
			_sfx("victory", -2.0)
			_sfx("coin", -6.0)
			banner_label.text = "VICTORY!"
			_burst_at(confetti_particles, hero_home + Vector3(0, 2.4, 0))
			_burst_at(heal_particles, enemy_home + Vector3(0, 1.4, 0))
			_play_anim(hero_anim, ["cheer", "jump_full_short", "jump"])
			var tw := create_tween()
			tw.tween_property(hero_node, "position:y", 0.4, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(hero_node, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"boss_enrage":
			boss_enraged_visual = true
			banner_label.text = "ENRAGED!"
			_sfx("explosion", -4.0, 0.55)
			_sfx("warden_zap", -5.0, 0.6)
			_float_text("ATK UP!", enemy_home + Vector3(0, 2.8, 0), Color(1.0, 0.3, 0.2), true)
			_flash(enemy_node, Color(1.0, 0.25, 0.15))
			shake_amp = 0.07 * a11y.shake_scale()
			var aura := enemy_inst.get_node_or_null("BossAura") as OmniLight3D if enemy_inst else null
			if aura:
				aura.light_color = Color(1.0, 0.2, 0.1)
				aura.light_energy = 1.6
			var rtw := create_tween()
			rtw.tween_property(rim_light, "light_color", Color(1.0, 0.25, 0.12), 0.25)
			await get_tree().create_timer(0.8).timeout
			banner_label.text = ""
		"hero_died":
			_sfx("defeat", -3.0)
			await _anim_death(hero_node, hero_anim, "hero")
			banner_label.text = "DEFEATED"
		"level_up":
			prog.grant_levelup_points()
			_sfx("levelup", -3.0)
			banner_label.text = "LEVEL UP!"
			_float_text("LEVEL UP!", hero_home + Vector3(0, 2.6, 0), Color(1.0, 0.85, 0.3), true)
			_burst_at(heal_particles, hero_home + Vector3(0, 1.4, 0))
			_burst_at(confetti_particles, hero_home + Vector3(0, 2.4, 0))
			_toast("Level up! Spend your stat point after the battle.", Color(1.0, 0.85, 0.35))
			CustomizationV5.apply_customization(hero_node, custom, logic.hero_level())
			_apply_armor_tint()
			await get_tree().create_timer(0.7).timeout
		_:
			await get_tree().create_timer(0.25).timeout

func _enemy_attack_sfx(eid: String) -> String:
	match eid:
		"moss_slime", "frost_slime":
			return "slime_splat"
		"cave_goblin":
			return "goblin_stab"
		"ember_wolf", "frost_wolf", "ash_hound":
			return "wolf_bite"
		"obsidian_warden", "frost_acolyte", "void_acolyte", "warden_elite", "boss_guardian":
			return "warden_zap"
		"ember_imp", "magma_imp":
			return "imp_cackle"
		"stone_golem", "ice_golem", "citadel_sentinel", "boss_frost":
			return "golem_slam"
		"ridge_drake_whelp", "boss_storm":
			return "fireburst"
	return "hit"


func _enemy_death_sfx(eid: String) -> String:
	match eid:
		"moss_slime", "frost_slime":
			return "slime_death"
		"cave_goblin":
			return "goblin_death"
		"ember_wolf", "frost_wolf", "ash_hound":
			return "wolf_death"
		"obsidian_warden", "frost_acolyte", "void_acolyte", "warden_elite", "boss_guardian":
			return "warden_death"
		"ember_imp", "magma_imp":
			return "imp_death"
		"stone_golem", "ice_golem", "citadel_sentinel", "boss_frost":
			return "golem_death"
		"ridge_drake_whelp", "boss_storm":
			return "explosion"
	return "enemy_death"


func _update_combo_label() -> void:
	if combo_label == null:
		return
	if combo >= 2:
		var milestone := combo_tracker.consume_milestone() if combo_tracker else ""
		combo_label.text = milestone if milestone != "" else "COMBO x%d" % combo
		combo_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if milestone != "" else Color(1.0, 0.72, 0.2))
		combo_label.modulate.a = 1.0
		combo_label.pivot_offset = combo_label.size * 0.5
		var pop := 1.6 if milestone != "" else 1.3
		var tw := create_tween()
		tw.tween_property(combo_label, "scale", Vector2.ONE * pop, 0.08)
		tw.tween_property(combo_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		combo_label.modulate.a = 0.0


func _flash_hit_vignette() -> void:
	if hit_flash == null:
		return
	if a11y and not a11y.flash_enabled():
		return
	hit_flash.color.a = 0.32 * (a11y.flash_alpha_scale() if a11y else 1.0)
	var tw := create_tween()
	tw.tween_property(hit_flash, "color:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _shake_enemy_hp() -> void:
	if enemy_hp_holder == null:
		return
	enemy_hp_holder.pivot_offset = enemy_hp_holder.size * 0.5
	var tw := create_tween()
	tw.tween_property(enemy_hp_holder, "rotation", deg_to_rad(1.6), 0.05)
	tw.tween_property(enemy_hp_holder, "rotation", deg_to_rad(-1.3), 0.06)
	tw.tween_property(enemy_hp_holder, "rotation", 0.0, 0.09)


func _anim_strike(attacker: Node3D, defender: Node3D, defender_home: Vector3, ev: Dictionary) -> void:
	var crit: bool = ev.get("critical", false)
	var dmg: int = int(ev.get("damage", 0))
	var a_home := attacker.position
	var dir := signf(defender_home.x - a_home.x)
	var hero_attacking := attacker == hero_node
	# Anticipation: pull back + lean, then lunge.
	var tw := create_tween()
	tw.tween_property(attacker, "position:x", a_home.x - dir * 0.38, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(attacker, "rotation:z", dir * 0.1, 0.14)
	tw.tween_callback(func() -> void:
		if hero_attacking:
			_sfx_at("quick" if String(ev.get("label", "")) == "Quick Strike" else "swing", attacker.position + Vector3(0, 1.2, 0), -5.0)
		else:
			_sfx_at(_enemy_attack_sfx(logic.current_enemy_id()), attacker.position + Vector3(0, 1.0, 0), -4.0))
	tw.tween_property(attacker, "position:x", defender_home.x - dir * 0.85, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(attacker, "rotation:z", -dir * 0.14, 0.15)
	await tw.finished
	_play_anim(hero_anim if attacker == hero_node else enemy_anim, ["attack", "bite_front", "weapon", "punch", "bite", "slash", "strike", "spellcast_shoot", "melee_attack", "earthquake", "rockdrops"])
	if crit:
		_sfx_at("crit", defender_home + Vector3(0, 1.1, 0), -2.0)
	else:
		_sfx_at("hit", defender_home + Vector3(0, 1.1, 0), -4.0)
	if hero_attacking and dmg > 0:
		if combo_tracker:
			combo_tracker.register_hit(crit)
			combo = combo_tracker.count
		else:
			combo += 1
		_update_combo_label()
		_shake_enemy_hp()
		_sword_trail()
	elif not hero_attacking and dmg > 0:
		combo = 0
		if combo_tracker:
			combo_tracker.register_miss_or_enemy_turn()
		_update_combo_label()
		_flash_hit_vignette()
		_sfx("hero_hurt", -5.0)
	_burst_at(hit_particles, defender_home + Vector3(0, 1.1, 0))
	shake_amp = 0.09 if crit else 0.05
	_flash(defender, Color(1.0, 0.5, 0.3))
	_play_anim(enemy_anim if defender == enemy_node else hero_anim, ["hitrecieve", "hitreact", "take damage", "hit_a", "hit"])
	if crit:
		_camera_punch()
		_float_text("CRITICAL %d" % dmg, defender_home + Vector3(0, 2.3, 0), Color(1.0, 0.8, 0.2), true)
	else:
		_float_text("%d" % dmg, defender_home + Vector3(0, 2.1, 0), Color.WHITE)
	await _hit_stop(0.09 if crit else 0.06)
	# Defender knockback + squash + recoil tilt (facial squash via head scale pop).
	var kb := create_tween()
	kb.tween_property(defender, "position:x", defender_home.x + dir * 0.42, 0.1)
	kb.parallel().tween_property(defender, "scale", Vector3(1.13, 0.8, 1.13), 0.1)
	kb.parallel().tween_property(defender, "rotation:z", dir * 0.16, 0.1)
	kb.tween_property(defender, "position:x", defender_home.x, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	kb.parallel().tween_property(defender, "scale", Vector3.ONE, 0.24)
	kb.parallel().tween_property(defender, "rotation:z", 0.0, 0.24)
	var back := create_tween()
	back.tween_property(attacker, "position:x", a_home.x, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	back.parallel().tween_property(attacker, "rotation:z", 0.0, 0.26)
	await kb.finished
	await get_tree().create_timer(0.12).timeout

func _anim_fireburst(ev: Dictionary) -> void:
	_sfx_at("fireburst_charge", hero_home + Vector3(0, 1.3, 0), -5.0)
	_play_anim(hero_anim, ["spellcast_shoot", "spellcast_raise", "throw"])
	var wind := create_tween()
	wind.tween_property(hero_node, "position:y", 0.3, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wind.tween_property(hero_node, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wind.finished
	# Projectile: glowing orb with trail + light, arcs to the enemy.
	var orb := MeshInstance3D.new()
	var osm := SphereMesh.new()
	osm.radius = 0.14
	osm.height = 0.28
	orb.mesh = osm
	var omat := _mat(Color(1.0, 0.5, 0.12), 0.3)
	omat.emission_enabled = true
	omat.emission = Color(1.0, 0.45, 0.1)
	omat.emission_energy_multiplier = 3.2
	orb.material_override = omat
	orb.position = hero_home + Vector3(0.5, 1.35, 0)
	add_child(orb)
	var trail := _make_burst(Color(1.0, 0.55, 0.15, 0.8), 18, 0.4, 0.05)
	trail.one_shot = false
	trail.emitting = true
	trail.position = orb.position
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 1.6
	light.omni_range = 4.5
	orb.add_child(light)
	var target := enemy_home + Vector3(0, 1.1, 0)
	_sfx_at("fireburst", hero_home + Vector3(0.5, 1.35, 0), -4.0)
	var tw := create_tween()
	tw.tween_property(orb, "position", target, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_callback(func() -> void: trail.position = orb.position)
	await tw.finished
	orb.queue_free()
	trail.queue_free()
	_sfx_at("explosion", target, -2.0)
	if combo_tracker:
		combo_tracker.register_hit(bool(ev.get("critical", false)))
		combo = combo_tracker.count
	else:
		combo += 1
	_update_combo_label()
	_shake_enemy_hp()
	_burst_at(burst_particles, target)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.55, 0.18)
	flash.light_energy = 3.2
	flash.omni_range = 6.0
	flash.position = target
	add_child(flash)
	var ftw := create_tween()
	ftw.tween_property(flash, "light_energy", 0.0, 0.35)
	ftw.tween_callback(flash.queue_free)
	_flash(enemy_node, Color(1.0, 0.45, 0.1))
	var crit: bool = ev.get("critical", false)
	_float_text(("CRITICAL " if crit else "") + "%d" % int(ev.get("damage", 0)), enemy_home + Vector3(0, 2.2, 0), PolishV5.damage_color(crit) if crit else Color(1.0, 0.6, 0.2), crit)
	if crit:
		_camera_punch()
	await _hit_stop(0.07)
	await get_tree().create_timer(0.3).timeout

func _anim_evade() -> void:
	_sfx_at("evade", hero_home + Vector3(0, 1.0, 0), -4.0)
	_play_anim(hero_anim, ["dodge_backward", "dodge", "jump"])
	var tw := create_tween()
	tw.tween_property(hero_node, "rotation:z", TAU, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(hero_node, "position:x", hero_home.x - 0.7, 0.22)
	tw.tween_property(hero_node, "position:x", hero_home.x, 0.23)
	await tw.finished
	hero_node.rotation.z = 0.0

func _anim_defend() -> void:
	_sfx_at("defend", hero_home + Vector3(0, 1.1, 0), -4.0)
	_play_anim(hero_anim, ["blocking", "block"])
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 0.95
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 0.8, 1.0, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = m
	ring.position = hero_home + Vector3(0, 1.0, 0)
	ring.rotation.x = deg_to_rad(90.0)
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 1.25, 0.4)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(ring.queue_free)
	await get_tree().create_timer(0.45).timeout

func _anim_death(node: Node3D, ap: AnimationPlayer, kind: String) -> void:
	_kill_idles()
	match kind:
		"moss_slime", "frost_slime":
			# Melt: squash flat and fade.
			_play_anim(ap, ["death"])
			var tw := create_tween()
			tw.tween_property(node, "scale", Vector3(1.35, 0.12, 1.35), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await tw.finished
		"obsidian_warden", "frost_acolyte", "void_acolyte", "warden_elite", "boss_guardian":
			# Construct shatter: flash, sink, dissolve into particles.
			_play_anim(ap, ["death"])
			_flash(node, Color(0.3, 0.9, 1.0))
			_burst_at(burst_particles, node.position + Vector3(0, 1.2, 0))
			var tw := create_tween()
			tw.tween_property(node, "position:y", -0.9, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "rotation:x", deg_to_rad(-24.0), 0.8)
			await tw.finished
		"ember_wolf", "frost_wolf", "ash_hound":
			_play_anim(ap, ["death"])
			var tw := create_tween()
			tw.tween_property(node, "rotation:z", deg_to_rad(84.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "position:y", 0.18, 0.55)
			await tw.finished
		"ember_imp", "magma_imp", "ridge_drake_whelp", "boss_storm":
			# Poof: spin, shrink into ember burst.
			_play_anim(ap, ["death"])
			_burst_at(burst_particles, node.position + Vector3(0, 0.8, 0))
			var tw := create_tween()
			tw.tween_property(node, "rotation:y", TAU * 2.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "scale", Vector3.ONE * 0.05, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "position:y", 0.5, 0.5)
			await tw.finished
		"stone_golem", "ice_golem", "citadel_sentinel", "boss_frost":
			# Crumble: shake, sink into the ground with dust.
			_play_anim(ap, ["death"])
			shake_amp = 0.08
			_burst_at(dust_particles, node.position + Vector3(0, 0.4, 0))
			var tw := create_tween()
			tw.tween_property(node, "position:y", -1.6, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "rotation:x", deg_to_rad(10.0), 0.85)
			await tw.finished
			_burst_at(dust_particles, node.position + Vector3(0, 0.3, 0))
		_:
			if _play_anim(ap, ["death", "die", "defeat"]):
				await get_tree().create_timer(1.0).timeout
			else:
				var tw := create_tween()
				tw.tween_property(node, "rotation:x", deg_to_rad(-88.0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.parallel().tween_property(node, "position:y", 0.25, 0.5)
				await tw.finished
	await get_tree().create_timer(0.3).timeout

# ---------------------------------------------------------------- lineup (capture)
func _build_lineup() -> void:
	_kill_idles()
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if ui_layer:
		ui_layer.visible = false
	if enemy_node:
		enemy_node.queue_free()
		enemy_node = null
	hero_node.position = Vector3(-3.45, 0, 0)
	lineup_nodes = [hero_node]
	var kinds := ["moss_slime", "cave_goblin", "ember_wolf", "ember_imp", "stone_golem", "obsidian_warden"]
	for i in kinds.size():
		var k: String = kinds[i]
		var n := _spawn_character(_enemy_asset(k), Vector3(-2.3 + float(i) * 1.15, 0, 0), ENEMY_HEIGHTS[k], false, k)
		var inst := n.get_child(0) as Node3D
		if inst:
			inst.rotation.y = deg_to_rad(24.0)
		_start_idle(n, _find_anim_player(n), false)
		if k == "moss_slime":
			enemy_inst = inst
			_start_slime_squash()
		lineup_nodes.append(n)
	if hero_inst:
		hero_inst.rotation.y = deg_to_rad(-24.0)
	_start_idle(hero_node, hero_anim, true)
	cam_base_pos = Vector3(0.0, 1.85, 20.0)
	cam_look = Vector3(0.0, 1.05, 0.0)
	camera.fov = 50.0

func _set_silhouette(on: bool, char_color: Color, bg_color: Color) -> void:
	var env := world_env.environment
	if on:
		env.background_mode = Environment.BG_COLOR
		env.background_color = bg_color
		env.fog_enabled = false
		sun_light.visible = false
		rim_light.visible = false
		for n in lineup_nodes:
			for mi in _each_mesh(n):
				mi.material_override = _unshaded(char_color)
				if mi.mesh:
					for i in mi.mesh.get_surface_count():
						mi.set_surface_override_material(i, _unshaded(char_color))
	else:
		env.background_mode = Environment.BG_SKY
		env.fog_enabled = true
		sun_light.visible = true
		rim_light.visible = true

# ===========================================================================
# v5 systems: story/quests, modes, customization, settings, polish hooks
# ===========================================================================

## v7 bug fix: keep centered panels inside narrow viewports (720 wide).
func _clamp_centered(panel: Control, max_w: float, max_h: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var w := minf(max_w, vp.x - 40.0)
	var h := minf(max_h, vp.y - 40.0)
	panel.offset_left = -w * 0.5
	panel.offset_right = w * 0.5
	panel.offset_top = -h * 0.5
	panel.offset_bottom = h * 0.5


func _v5_panel(title_text: String, width: float = 900.0, height: float = 1300.0, close_text: String = "Close") -> PanelContainer:
	# v6: dim layer — tap outside the panel closes it; big Close button too.
	var dim := ColorRect.new()
	dim.name = "PanelDim"
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(dim)
	var p := PanelContainer.new()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.set_meta("v7_max_w", width)
	p.set_meta("v7_max_h", height)
	_clamp_centered(p, width, height)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.09, 0.07, 0.97)
	psb.border_color = Color(1.0, 0.75, 0.3)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(20)
	psb.shadow_size = 10
	psb.shadow_color = Color(0, 0, 0, 0.55)
	p.add_theme_stylebox_override("panel", psb)
	var vb := VBoxContainer.new()
	vb.name = "VB"
	vb.add_theme_constant_override("separation", 16)
	var t := Label.new()
	t.text = title_text
	t.add_theme_font_size_override("font_size", 58)
	t.add_theme_color_override("font_color", Color(1.0, 0.62, 0.1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	# v6: breadcrumb — area + resources on every panel.
	var crumb := Label.new()
	crumb.name = "Breadcrumb"
	crumb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crumb.add_theme_font_size_override("font_size", 32)
	crumb.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vb.add_child(crumb)
	p.add_child(vb)
	ui_layer.add_child(p)
	p.set_meta("dim", dim)
	var close_btn := Button.new()
	close_btn.name = "PanelClose"
	close_btn.text = close_text
	close_btn.add_theme_font_size_override("font_size", 40)
	close_btn.custom_minimum_size = Vector2(260, UxV6.TOP_BTN_H)
	close_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_btn.offset_left = -288
	close_btn.offset_right = -28
	close_btn.offset_top = 24
	close_btn.offset_bottom = 24 + UxV6.TOP_BTN_H
	dim.add_child(close_btn)
	close_btn.pressed.connect(func() -> void: _close_v5_panel(p))
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_close_v5_panel(p))
	_refresh_breadcrumbs()
	return p


## v6: close a _v5_panel (dim + panel). Story panels skip the story.
func _close_v5_panel(p: PanelContainer) -> void:
	if p == null or not is_instance_valid(p):
		return
	_sfx("ui_back", -5.0)
	if p == story_panel or p == ending_panel:
		_skip_story()
		return
	p.visible = false
	if p.has_meta("dim"):
		(p.get_meta("dim") as Control).visible = false


func _show_v5_panel(p: PanelContainer) -> void:
	if p.has_meta("dim"):
		(p.get_meta("dim") as Control).visible = true
	p.visible = true
	_show_panel_fx(p)
	_refresh_breadcrumbs()


func _breadcrumb_text() -> String:
	return "%s  ·  Gold %d  ·  Gems %d  ·  Lv %d" % [_area_display_name(stage_area), logic.hero_gold(), logic.hero_gems(), logic.hero_level()]


func _refresh_breadcrumbs() -> void:
	for p in [story_panel, ending_panel, quest_panel, modes_panel, craft_panel, ach_panel, companion_panel, import_panel]:
		if p and is_instance_valid(p):
			var crumb := p.find_child("Breadcrumb", true, false) as Label
			if crumb:
				crumb.text = _breadcrumb_text()


func _v5_btn(text: String, color: Color, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", UxV6.BATTLE_BTN_FONT)
	b.custom_minimum_size = Vector2(0, UxV6.BATTLE_BTN_H)
	_style_btn(b, color)
	b.pressed.connect(fn)
	return b


func _v5_label(text: String, size: int = 34, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _music_for_context() -> void:
	if music_v5 == null:
		return
	if title_panel and is_instance_valid(title_panel) and title_panel.visible:
		music_v5.play_title()
	elif battle_started:
		music_v5.crossfade_for_area(stage_area, boss_mode)
	else:
		music_v5.play_title()


func _show_area_banner(variant: String) -> void:
	if ui_layer == null:
		return
	var area_name := _area_display_name(variant)
	var sub := StoryV5.area_intro(_prog_id(_logic_area_for_variant(variant)))
	PolishV5.play_area_banner(ui_layer, area_name, sub, a11y.reduce_flash if a11y else false)


func _sword_trail() -> void:
	# v5: sword trail burst in the hero's tier trail color.
	var color := CustomizationV5.trail_color_for_level(logic.hero_level())
	var trail := _make_burst(color, 14, 0.35, 0.05)
	trail.position = hero_home + Vector3(0.6, 1.25, 0)
	trail.one_shot = true
	trail.emitting = true
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(trail.queue_free)


func _mode_crit_heal(ev: Dictionary) -> void:
	if active_mode != "daily" or not bool(ev.get("critical", false)):
		return
	var healed := logic.mode_heal(ModesV5.modifier_crit_heal(String(daily_run.get("modifier", "")), int(ev.get("damage", 0))))
	if healed > 0:
		_float_text("+%d" % healed, hero_home + Vector3(0, 2.3, 0), Color(0.5, 1.0, 0.6))
		_burst_at(heal_particles, hero_home + Vector3(0, 1.2, 0))
		_refresh_ui()


# ---------------------------------------------------------------- story UI
func _show_story_intro() -> void:
	_story_ending = false
	_story_chapter2 = false
	_story_page = 0
	_render_story_panel()


func _show_ending() -> void:
	_story_ending = true
	_story_chapter2 = false
	_story_page = 0
	_render_story_panel()


## v7: Chapter 2 intro (after the Citadel boss quest) + Chapter 2 ending.
func _show_chapter2_intro() -> void:
	_story_ending = false
	_story_chapter2 = true
	_story_page = 0
	_render_story_panel()


func _show_chapter2_ending() -> void:
	_story_ending = true
	_story_chapter2 = true
	_story_page = 0
	_render_story_panel()


func _skip_story() -> void:
	if story_panel and is_instance_valid(story_panel):
		story_panel.visible = false
		if story_panel.has_meta("dim"):
			(story_panel.get_meta("dim") as Control).visible = false
	if ending_panel and is_instance_valid(ending_panel):
		ending_panel.visible = false
		if ending_panel.has_meta("dim"):
			(ending_panel.get_meta("dim") as Control).visible = false
	if _story_chapter2 and _story_ending:
		story_state = StoryV5.mark_chapter2_ending_seen(story_state)
	elif _story_chapter2:
		story_state = StoryV5.mark_chapter2_intro_seen(story_state)
	elif _story_ending:
		story_state = StoryV5.mark_ending_seen(story_state)
	else:
		story_state = StoryV5.mark_intro_seen(story_state, true)
	_save_progress()


func _render_story_panel() -> void:
	var panels: Array
	if _story_chapter2:
		panels = StoryV5.CHAPTER2_ENDING_PANELS if _story_ending else StoryV5.CHAPTER2_INTRO_PANELS
	else:
		panels = StoryV5.ENDING_PANELS if _story_ending else StoryV5.INTRO_PANELS
	var panel_ref := ending_panel if _story_ending else story_panel
	if panel_ref == null or not is_instance_valid(panel_ref):
		panel_ref = _v5_panel("★ THE END ★" if _story_ending else ("CHAPTER 2" if _story_chapter2 else "EMBER QUEST"), 900.0, 1300.0, "Skip")
		if _story_ending:
			ending_panel = panel_ref
		else:
			story_panel = panel_ref
	var vb: VBoxContainer = panel_ref.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text in ["★ THE END ★", "EMBER QUEST", "CHAPTER 2"]:
			continue
		c.queue_free()
	var page: Dictionary = panels[clampi(_story_page, 0, panels.size() - 1)]
	var pt := _v5_label(String(page.get("title", "")), 50, Color(1.0, 0.85, 0.35))
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(pt)
	var body := _v5_label(String(page.get("body", "")), 38)
	body.custom_minimum_size = Vector2(0, 380)
	vb.add_child(body)
	var dots := _v5_label("%d / %d" % [_story_page + 1, panels.size()], 32, Color(0.75, 0.8, 0.85))
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(dots)
	var last := _story_page >= panels.size() - 1
	vb.add_child(_v5_btn("Begin the Adventure!" if (last and not _story_ending) else ("Credits" if last else "Next"), Color(0.85, 0.45, 0.08), func() -> void:
		_sfx("ui_confirm", -5.0)
		if last:
			if _story_ending:
				_render_credits()
			else:
				_skip_story()
		else:
			_story_page += 1
			_render_story_panel()))
	vb.add_child(_v5_btn("Skip", Color(0.35, 0.2, 0.14), func() -> void:
		_sfx("ui_back", -5.0)
		_skip_story()))
	_show_v5_panel(panel_ref)
	a11y.apply_to_control_tree(panel_ref)


func _render_credits() -> void:
	var vb: VBoxContainer = ending_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == "★ THE END ★":
			continue
		c.queue_free()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 640)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 10)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for line in StoryV5.CREDITS_LINES:
		var l := _v5_label(String(line), 34)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(l)
	scroll.add_child(lines)
	vb.add_child(scroll)
	vb.add_child(_v5_btn("Back to the Adventure", Color(0.85, 0.45, 0.08), func() -> void:
		_sfx("ui_confirm", -5.0)
		_skip_story()))
	a11y.apply_to_control_tree(ending_panel)


# ---------------------------------------------------------------- v7 panels
func _show_crafting() -> void:
	if craft_panel == null or not is_instance_valid(craft_panel):
		craft_panel = _v5_panel(_tr("crafting").to_upper(), 920.0, 1650.0)
	var vb: VBoxContainer = craft_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == _tr("crafting").to_upper():
			continue
		c.queue_free()
	var mat_line := "◆ %s ×%d   ❄ %s ×%d\n⚓ %s ×%d   ★ %s ×%d" % [
		CraftingV7.material_name("ember_shard"), CraftingV7.material_count(crafting_state, logic.hero, "ember_shard"),
		CraftingV7.material_name("frost_crystal"), CraftingV7.material_count(crafting_state, logic.hero, "frost_crystal"),
		CraftingV7.material_name("harbor_pearl"), CraftingV7.material_count(crafting_state, logic.hero, "harbor_pearl"),
		CraftingV7.material_name("star_iron"), CraftingV7.material_count(crafting_state, logic.hero, "star_iron")]
	var ml := _v5_label(mat_line, 34, Color(0.75, 0.9, 1.0))
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ml)
	vb.add_child(_v5_label("%s: %s (+%d)   ·   %s: %s" % [_tr("sword"), String(logic.hero.get("weapon", "")), int(crafting_state.get("sword_plus", 0)), _tr("armor"), String(logic.hero.get("armor", ""))], 34))
	for recipe_id in ["sword", "armor", "greater_potion", "revive_feather"]:
		var rid: String = recipe_id
		var chk := CraftingV7.can_craft(crafting_state, logic.hero, rid)
		var label := ""
		for line in CraftingV7.recipe_lines(crafting_state, logic.hero):
			if String(line).to_lower().contains(rid.split("_")[0]):
				label = String(line)
				break
		if label == "":
			label = rid
		var b := _v5_btn(label.replace(" — ", "\n"), Color(0.85, 0.45, 0.08) if bool(chk.get("ok", false)) else Color(0.3, 0.3, 0.32), func() -> void:
			var r := CraftingV7.craft(crafting_state, logic.hero, rid)
			if bool(r.get("ok", false)):
				crafting_state = r.get("state", crafting_state)
				logic.hero = r.get("hero", logic.hero)
				_sfx("coin", -3.0)
				_sfx("golem_slam", -8.0, 1.4)
				_burst_at(burst_particles, hero_home + Vector3(0, 1.4, 0))
				_float_text(String(r.get("message", "Forged!")), hero_home + Vector3(0, 2.4, 0), CraftingV7.forge_spark_color(rid), true)
				if rid == "sword":
					_record_achievement({"type": "forge", "sword_plus": int(crafting_state.get("sword_plus", 0))})
				elif rid == "armor":
					_record_achievement({"type": "armor", "tier": int(crafting_state.get("armor_tier", 0))})
					CustomizationV5.apply_customization(hero_node, custom, logic.hero_level())
				_save_progress()
				_refresh_ui()
				_show_crafting()
			else:
				_sfx("ui_back", -5.0)
				_toast(String(r.get("message", chk.get("reason", ""))), Color(1.0, 0.6, 0.5)))
		b.disabled = not bool(chk.get("ok", false))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 44)
		vb.add_child(b)
	vb.add_child(_v5_label("%s ×%d   ·   %s ×%d" % [_tr("greater_potion"), int(crafting_state.get("greater_potions", 0)), _tr("revive_feather"), int(crafting_state.get("revive_feathers", 0))], 34))
	vb.add_child(_v5_btn(_tr("close"), Color(0.35, 0.2, 0.14), func() -> void: _close_v5_panel(craft_panel)))
	_show_v5_panel(craft_panel)
	a11y.apply_to_control_tree(craft_panel)


func _show_achievements() -> void:
	if ach_panel == null or not is_instance_valid(ach_panel):
		ach_panel = _v5_panel(_tr("achievements").to_upper(), 920.0, 1650.0)
	var vb: VBoxContainer = ach_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == _tr("achievements").to_upper():
			continue
		c.queue_free()
	var head := _v5_label("%d / %d" % [AchievementsV7.unlocked_count(achievements_state), AchievementsV7.DEFS.size()], 40, Color(1.0, 0.85, 0.35))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 1050)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 12)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for entry in AchievementsV7.lines(achievements_state):
		var done := bool(entry.get("done", false))
		var l := _v5_label("%s %s — %s  (%d/%d)" % ["★" if done else "☆", String(entry.get("title", "")), String(entry.get("desc", "")), int(entry.get("current", 0)), int(entry.get("goal", 1))], 30, Color(1.0, 0.85, 0.35) if done else Color(0.85, 0.88, 0.9))
		lines.add_child(l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 18)
		bar.max_value = maxi(1, int(entry.get("goal", 1)))
		bar.value = int(entry.get("current", 0))
		bar.show_percentage = false
		lines.add_child(bar)
	scroll.add_child(lines)
	vb.add_child(scroll)
	vb.add_child(_v5_btn(_tr("close"), Color(0.35, 0.2, 0.14), func() -> void: _close_v5_panel(ach_panel)))
	_show_v5_panel(ach_panel)
	a11y.apply_to_control_tree(ach_panel)


func _show_companion() -> void:
	if companion_panel == null or not is_instance_valid(companion_panel):
		companion_panel = _v5_panel(_tr("companion").to_upper(), 920.0, 1300.0)
	var vb: VBoxContainer = companion_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == _tr("companion").to_upper():
			continue
		c.queue_free()
	if not bool(companion_state.get("unlocked", false)):
		vb.add_child(_v5_label(_tr("companion_locked"), 36))
	else:
		for line in CompanionV7.portrait_lines(companion_state):
			vb.add_child(_v5_label(String(line), 36))
		var name_edit := LineEdit.new()
		name_edit.text = String(companion_state.get("name", "Ember"))
		name_edit.max_length = 12
		name_edit.add_theme_font_size_override("font_size", 40)
		name_edit.custom_minimum_size = Vector2(0, UxV6.TOP_BTN_H)
		vb.add_child(name_edit)
		vb.add_child(_v5_btn(_tr("rename"), Color(0.25, 0.4, 0.6), func() -> void:
			var r: Dictionary = CompanionV7.rename(companion_state, name_edit.text)
			if bool(r.get("ok", false)):
				companion_state = r.get("state", companion_state)
				_save_progress()
				_sfx("ui_confirm", -5.0)
				_show_companion()
			else:
				_sfx("ui_back", -5.0)))
		for pid in ["crit", "heal"]:
			var pp: String = pid
			var pdef: Dictionary = CompanionV7.PASSIVES.get(pp, {})
			var active := String(companion_state.get("passive", "crit")) == pp
			var pb := _v5_btn("%s %s\n%s" % ["●" if active else "○", String(pdef.get("name", pp)), String(pdef.get("desc", ""))], Color(0.85, 0.45, 0.08) if active else Color(0.3, 0.32, 0.38), func() -> void:
				var r2: Dictionary = CompanionV7.set_passive(companion_state, pp)
				if bool(r2.get("ok", false)):
					companion_state = r2.get("state", companion_state)
					_refresh_crit()
					_save_progress()
					_sfx("ui_confirm", -5.0)
					_show_companion())
			pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pb.clip_text = true
			pb.add_theme_font_size_override("font_size", 44)
			vb.add_child(pb)
	vb.add_child(_v5_btn(_tr("close"), Color(0.35, 0.2, 0.14), func() -> void: _close_v5_panel(companion_panel)))
	_show_v5_panel(companion_panel)
	a11y.apply_to_control_tree(companion_panel)


# ---------------------------------------------------------------- quest log
func _show_quests() -> void:
	if quest_panel == null or not is_instance_valid(quest_panel):
		quest_panel = _v5_panel("QUEST LOG", 900.0, 1600.0)
	var vb: VBoxContainer = quest_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == "QUEST LOG":
			continue
		c.queue_free()
	if int(story_state.get("battles", 0)) == 0:
		var empty_lab := _v5_label("No quests yet — start a battle to begin your first quest!", 36, Color(1.0, 0.85, 0.35))
		empty_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(empty_lab)
	var claimable := StoryV5.claimable_quests(story_state)
	if not claimable.is_empty():
		vb.add_child(_v5_btn("Claim %d reward(s)" % claimable.size(), Color(0.75, 0.6, 0.15), func() -> void:
			var res := StoryV5.claim_all_rewards(story_state)
			story_state = res["state"]
			logic.hero = StoryV5.apply_reward_to_hero(logic.hero, res.get("reward", {}), claimable.size())
			_sfx("coin", -3.0)
			_sfx("levelup", -5.0)
			_save_progress()
			_refresh_ui()
			_show_quests()))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 980)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 8)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for line in StoryV5.quest_log_lines(story_state):
		var l := _v5_label(String(line), 34)
		lines.add_child(l)
	scroll.add_child(lines)
	vb.add_child(scroll)
	vb.add_child(_v5_btn("Close", Color(0.35, 0.2, 0.14), func() -> void:
		_close_v5_panel(quest_panel)))
	_show_v5_panel(quest_panel)
	a11y.apply_to_control_tree(quest_panel)
	_mark_visited("quests")


# ---------------------------------------------------------------- customize
func _show_customize() -> void:
	if custom_panel == null or not is_instance_valid(custom_panel):
		var holder := Control.new()
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_layer.add_child(holder)
		custom_panel = CustomizationV5.build_customization_panel(holder, custom, func(updated: Dictionary) -> void:
			custom = CustomizationV5.normalize_customization(updated)
			CustomizationV5.apply_to_hero(logic.hero, custom)
			CustomizationV5.apply_customization(hero_node, custom, logic.hero_level())
			_sfx("click", -5.0)
			_save_progress()
			_refresh_ui()
			_refresh_title_save_label())
		# Center the panel (builder leaves anchors unset).
		custom_panel.anchor_left = 0.5
		custom_panel.anchor_right = 0.5
		custom_panel.anchor_top = 0.5
		custom_panel.anchor_bottom = 0.5
		custom_panel.offset_left = -470
		custom_panel.offset_right = 470
		custom_panel.offset_top = -680
		custom_panel.offset_bottom = 680
		# Wrap with a close button under the panel content.
		var close_btn := _v5_btn("Done", Color(0.85, 0.45, 0.08), func() -> void:
			custom_panel.visible = false
			_sfx("ui_confirm", -5.0))
		var vb: VBoxContainer = null
		for child in custom_panel.get_children():
			if child is VBoxContainer:
				vb = child as VBoxContainer
				break
		if vb:
			vb.add_child(close_btn)
		else:
			custom_panel.add_child(close_btn)
		a11y.apply_to_control_tree(custom_panel)
	else:
		CustomizationV5.refresh_customization_panel(custom_panel, custom)
	custom_panel.visible = true
	_show_panel_fx(custom_panel)
	_mark_visited("custom")


# ---------------------------------------------------------------- settings
func _settings_state() -> Dictionary:
	return PolishV5.merge_settings_state(
		{"muted": muted, "speed": speed_mult, "music_vol": music_vol, "sfx_vol": sfx_vol, "one_hand": one_hand, "orientation": orientation, "auto_battle": auto_battle, "confirm_quit": confirm_quit},
		{"high_contrast": a11y.high_contrast, "text_size": a11y.text_size, "reduce_flash": a11y.reduce_flash})


func _apply_setting(key: String, value: Variant) -> void:
	match key:
		"music_vol":
			music_vol = clampf(float(value), 0.0, 1.0)
			_apply_bus_volumes()
		"sfx_vol":
			sfx_vol = clampf(float(value), 0.0, 1.0)
			_apply_bus_volumes()
			_sfx("click", -6.0)
		"muted":
			_set_muted(bool(value))
		"speed":
			speed_mult = clampf(float(value), 1.0, 2.0)
			Engine.time_scale = speed_mult
		"high_contrast":
			a11y.high_contrast = bool(value)
			a11y.apply_to_control_tree(ui_root)
			_apply_a11y_to_panels()
			a11y.apply_outlines(hero_node, a11y.high_contrast)
			if enemy_node and is_instance_valid(enemy_node):
				a11y.apply_outlines(enemy_node, a11y.high_contrast)
		"text_size":
			a11y.text_size = String(value)
			a11y.apply_to_control_tree(ui_root)
			_apply_a11y_to_panels()
			_apply_responsive_layout()
		"reduce_flash":
			a11y.reduce_flash = bool(value)
		"one_hand":
			one_hand = UxV6.validate_one_hand(String(value))
			_apply_one_hand()
		"orientation":
			orientation = UxV6.validate_orientation(String(value))
			_apply_orientation()
		"auto_battle":
			auto_battle = bool(value)
			_auto_acc = 0.0
			if auto_button:
				auto_button.text = "Auto: ON" if auto_battle else "Auto: OFF"
		"confirm_quit":
			confirm_quit = bool(value)
		"language":
			lang = I18nV7.normalize_lang(String(value))
			_refresh_ui()
			_refresh_top_bar()
		"replay_tutorial":
			tutorial_done = false
			_save_settings()
			if battle_started and not logic.battle_over():
				_maybe_start_tutorial(true)
			else:
				_toast("Tutorial will guide your next battle.")
			return
	_save_settings()
	a11y.save_settings()
	_refresh_top_bar()
	_refresh_a11y_buttons()


func _show_settings() -> void:
	if settings_panel == null or not is_instance_valid(settings_panel):
		settings_panel = PolishV5.build_settings_panel(ui_layer, _settings_state(), {
			"setting_changed": func(key: String, value: Variant) -> void: _apply_setting(key, value),
			"closed": func() -> void: _sfx("ui_back", -5.0),
		})
		a11y.apply_to_control_tree(settings_panel)
	else:
		settings_panel.refresh(_settings_state())
	_attach_v7_settings(settings_panel)
	settings_panel.visible = true
	_show_panel_fx(settings_panel)


## v7: language picker + save export/import, appended to the settings panel.
func _attach_v7_settings(panel: Control) -> void:
	if panel.has_meta("v7_attached"):
		return
	panel.set_meta("v7_attached", true)
	var vb := panel.find_child("SettingsVB", true, false) as VBoxContainer
	if vb == null:
		for c in panel.find_children("*", "VBoxContainer", true, false):
			vb = c as VBoxContainer
			break
	if vb == null:
		return
	var lang_btn := Button.new()
	lang_btn.name = "LangButton"
	lang_btn.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
	lang_btn.add_theme_font_size_override("font_size", 38)
	_style_btn(lang_btn, Color(0.25, 0.4, 0.6))
	lang_btn.text = "%s: %s" % [_tr("language"), String(I18nV7.LANGS.get(lang, "English"))]
	lang_btn.pressed.connect(func() -> void:
		lang = "es" if lang == "en" else "en"
		lang_btn.text = "%s: %s" % [_tr("language"), String(I18nV7.LANGS.get(lang, "English"))]
		_save_settings()
		_refresh_ui()
		_refresh_top_bar()
		_sfx("click", -5.0)
		_toast(_tr("story_en_note")))
	vb.add_child(lang_btn)
	var export_btn := Button.new()
	export_btn.name = "ExportSaveButton"
	export_btn.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
	export_btn.add_theme_font_size_override("font_size", 38)
	_style_btn(export_btn, Color(0.2, 0.5, 0.32))
	export_btn.text = _tr("export_save")
	export_btn.pressed.connect(func() -> void: _export_save())
	vb.add_child(export_btn)
	var import_btn := Button.new()
	import_btn.name = "ImportSaveButton"
	import_btn.custom_minimum_size = Vector2(0, UxV6.NAV_BTN_H)
	import_btn.add_theme_font_size_override("font_size", 38)
	_style_btn(import_btn, Color(0.55, 0.35, 0.12))
	import_btn.text = _tr("import_save")
	import_btn.pressed.connect(func() -> void: _import_save())
	vb.add_child(import_btn)


func _current_save_dict() -> Dictionary:
	return Progression.serialize(logic.hero, prog.state_dict(), logic.inventory, logic.bosses_defeated, logic.current_area, logic.quests, logic.story_chapter, logic.selected_branch, story_state, modes_bests, _v7_state())


func _export_save() -> void:
	var save := _current_save_dict()
	var r := SaveTransferV7.write_export(save)
	DisplayServer.clipboard_set(SaveTransferV7.clipboard_text(save))
	if bool(r.get("ok", false)):
		_sfx("coin", -4.0)
		_toast("%s\n%s" % [_tr("save_exported"), SaveTransferV7.summary(save)], Color(0.6, 1.0, 0.75))
	else:
		_sfx("ui_back", -5.0)
		_toast(String(r.get("error", "Export failed.")), Color(1.0, 0.5, 0.4))


func _import_save() -> void:
	var text := DisplayServer.clipboard_get()
	var r := SaveTransferV7.import_string(text)
	if not bool(r.get("ok", false)):
		r = SaveTransferV7.read_import_file()
	if not bool(r.get("ok", false)):
		_sfx("ui_back", -5.0)
		_toast(String(r.get("error", "No save found to import.")), Color(1.0, 0.5, 0.4))
		return
	var incoming: Dictionary = r.get("save", {})
	if import_panel == null or not is_instance_valid(import_panel):
		import_panel = _v5_panel(_tr("import_save").to_upper(), 880.0, 900.0)
	var vb: VBoxContainer = import_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == _tr("import_save").to_upper():
			continue
		c.queue_free()
	vb.add_child(_v5_label(_tr("import_confirm"), 36))
	vb.add_child(_v5_label(SaveTransferV7.summary(incoming), 40, Color(1.0, 0.85, 0.35)))
	vb.add_child(_v5_btn(_tr("import_save"), Color(0.85, 0.45, 0.08), func() -> void:
		var f := FileAccess.open(GameLogic.SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(Progression.deserialize(incoming)))
			f.close()
		_close_v5_panel(import_panel)
		_load_progress_v4()
		_refresh_crit()
		_build_stage_for_area(logic.current_area)
		_spawn_companion()
		_refresh_ui()
		_refresh_top_bar()
		_sfx("levelup", -4.0)
		_toast(_tr("save_imported"), Color(0.6, 1.0, 0.75))))
	vb.add_child(_v5_btn(_tr("close"), Color(0.35, 0.2, 0.14), func() -> void: _close_v5_panel(import_panel)))
	_show_v5_panel(import_panel)
	a11y.apply_to_control_tree(import_panel)


# ---------------------------------------------------------------- modes UI
func _show_modes() -> void:
	if modes_panel == null or not is_instance_valid(modes_panel):
		modes_panel = _v5_panel("CHALLENGE MODES", 900.0, 1550.0)
	var vb: VBoxContainer = modes_panel.get_node("VB")
	for c in vb.get_children():
		if c.name == "Breadcrumb":
			continue
		if c is Label and (c as Label).text == "CHALLENGE MODES":
			continue
		c.queue_free()
	var prog_state := prog.state_dict()
	for mode_def in ModesV5.MODES:
		var mid := String(mode_def.get("id", ""))
		var unlocked := ModesV5.mode_unlocked(mid, prog_state)
		var label := "%s — %s" % [String(mode_def.get("name", mid)), String(mode_def.get("desc", ""))]
		if not unlocked:
			label += "  (%s)" % ModesV5.mode_lock_hint(mid, prog_state)
		var b := _v5_btn(label, Color(0.85, 0.45, 0.08) if unlocked else Color(0.3, 0.3, 0.32), func() -> void:
			if not ModesV5.mode_unlocked(mid, prog.state_dict()):
				_sfx("ui_back", -5.0)
				return
			_sfx("ui_confirm", -4.0)
			modes_panel.visible = false
			if mid == "endless":
				_start_endless()
			elif mid == "daily":
				_start_daily()
			else:
				_start_boss_rush())
		b.disabled = not unlocked
		vb.add_child(b)
	var daily := ModesV5.daily_sequence(ModesV5.daily_today())
	vb.add_child(_v5_label("Today's Daily: %s — %s" % [String(daily.get("modifier", "")), ModesV5.modifier_description(String(daily.get("modifier", "")))], 34, Color(1.0, 0.85, 0.35)))
	var bests_title := _v5_label("★ LOCAL BESTS ★", 40, Color(1.0, 0.85, 0.35))
	bests_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(bests_title)
	for line in ModesV5.bests_lines(modes_bests):
		vb.add_child(_v5_label(String(line), 34))
	vb.add_child(_v5_btn("Close", Color(0.35, 0.2, 0.14), func() -> void:
		_close_v5_panel(modes_panel)))
	_show_v5_panel(modes_panel)
	a11y.apply_to_control_tree(modes_panel)
	_mark_visited("modes")


func _ensure_mode_hud() -> void:
	if mode_hud and is_instance_valid(mode_hud):
		return
	mode_hud = Label.new()
	mode_hud.add_theme_font_size_override("font_size", 40)
	mode_hud.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	mode_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mode_hud.offset_left = -400
	mode_hud.offset_right = 400
	mode_hud.offset_top = 405
	mode_hud.offset_bottom = 470
	mode_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(mode_hud)


func _refresh_mode_hud() -> void:
	_ensure_mode_hud()
	match active_mode:
		"endless":
			mode_hud.text = "ENDLESS  Wave %d   Score %d" % [int(endless_run.get("wave", 1)), int(endless_run.get("score", 0))]
			mode_hud.visible = true
		"daily":
			mode_hud.text = "DAILY %s  Foe %d/%d · %s" % [String(daily_run.get("date", "")), int(daily_run.get("index", 0)) + 1, ModesV5.DAILY_ENEMY_COUNT, String(daily_run.get("modifier", ""))]
			mode_hud.visible = true
		"boss_rush":
			var t: Dictionary = rush_run.get("timer", {})
			mode_hud.text = "BOSS RUSH  Boss %d/%d   %s" % [int(rush_run.get("index", 0)) + 1, ModesV5.BOSS_ORDER.size(), ModesV5.format_time(ModesV5.timer_elapsed_ms(t, Time.get_ticks_msec()))]
			mode_hud.visible = true
		_:
			mode_hud.visible = false


func _stage_mode_enemy(foe: Dictionary, is_boss: bool) -> void:
	logic.enemy = foe
	logic.current_area = String(foe.get("area_id", logic.current_area))
	logic._reset_battle_fields()
	logic.set("_battle_prepared", true)
	logic._log_lines = ["%s blocks the path!" % String(foe.get("name", "A foe"))]
	var variant := _variant_for_logic_area(logic.current_area)
	if variant != stage_area:
		_build_stage_for_area(variant)
	_refresh_top_bar()
	_refresh_mode_hud()
	_new_battle(is_boss, true)
	if enemy_node and is_instance_valid(enemy_node):
		var sm := float(foe.get("scale_mult", 1.0))
		if sm != 1.0:
			enemy_node.scale = Vector3.ONE * sm


func _variant_for_logic_area(logic_area: String) -> String:
	# Stage variants mirror logic areas (night glade is cosmetic-only).
	return logic_area


func _mode_run_active() -> bool:
	match active_mode:
		"endless":
			return not bool(endless_run.get("finished", false))
		"daily":
			return not bool(daily_run.get("finished", false))
		"boss_rush":
			return not bool(rush_run.get("finished", false))
	return false


func _mode_next_label() -> String:
	match active_mode:
		"endless":
			return "Next Wave"
		"daily":
			return "Next Foe"
		"boss_rush":
			return "Next Boss"
	return "Next"


func _start_endless() -> void:
	_exit_mode()
	active_mode = "endless"
	endless_run = ModesV5.endless_run_new(rng.randi())
	_hide_screens()
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if title_glow_tween:
		title_glow_tween.kill()
	var foe := ModesV5.endless_build_enemy(1, int(endless_run["seed"]))
	_stage_mode_enemy(foe, false)
	_show_turn("Endless — Wave 1!")


func _start_daily() -> void:
	_exit_mode()
	active_mode = "daily"
	daily_run = ModesV5.daily_run_new(ModesV5.daily_today())
	var mod := String(daily_run.get("modifier", ""))
	logic.mode_crit_mult = ModesV5.modifier_damage_mult(mod, true)
	logic.mode_block_potion = not ModesV5.modifier_allows_potion(mod)
	logic.mode_block_defend = not ModesV5.modifier_allows_defend(mod)
	logic.mode_quick_cd_override = ModesV5.modifier_quick_strike_cooldown(mod)
	_hide_screens()
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if title_glow_tween:
		title_glow_tween.kill()
	var foe := ModesV5.daily_build_enemy(String(daily_run["date"]), 0)
	_stage_mode_enemy(foe, false)
	_show_turn("Daily Challenge: %s" % mod)


func _start_boss_rush() -> void:
	_exit_mode()
	active_mode = "boss_rush"
	rush_run = ModesV5.boss_rush_run_new(logic.hero_level(), Time.get_ticks_msec())
	_hide_screens()
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if title_glow_tween:
		title_glow_tween.kill()
	var foe := ModesV5.boss_rush_build_enemy(0, logic.hero_level())
	_stage_mode_enemy(foe, true)


func _mode_next() -> void:
	match active_mode:
		"endless":
			var wave := int(endless_run.get("wave", 1))
			var foe := ModesV5.endless_build_enemy(wave, int(endless_run["seed"]))
			_stage_mode_enemy(foe, ModesV5.endless_wave_kind(wave) == "boss")
		"daily":
			var foe2 := ModesV5.daily_build_enemy(String(daily_run["date"]), int(daily_run.get("index", 0)))
			_stage_mode_enemy(foe2, false)
		"boss_rush":
			var foe3 := ModesV5.boss_rush_build_enemy(int(rush_run.get("index", 0)), logic.hero_level())
			_stage_mode_enemy(foe3, true)


func _exit_mode() -> void:
	if active_mode == "":
		return
	active_mode = ""
	endless_run = {}
	daily_run = {}
	rush_run = {}
	logic.clear_mode_modifiers()
	_refresh_mode_hud()


## v7: record an achievement event; toast anything newly unlocked.
func _record_achievement(event: Dictionary) -> void:
	var res: Dictionary = AchievementsV7.record(achievements_state, event)
	achievements_state = res.get("state", achievements_state)
	for aid in res.get("newly_unlocked", []):
		_toast(AchievementsV7.toast_text(String(aid)), Color(1.0, 0.85, 0.35))
		_sfx("levelup", -5.0)


func _on_battle_finished() -> void:
	# v5: story quests + mode bookkeeping at battle end.
	story_state = StoryV5.note_battle(story_state)
	_quest_notes = []
	_mode_note = ""
	if active_mode != "":
		_on_mode_battle_finished()
		return
	if logic.victory():
		# v7: material drop + achievements.
		var drop := CraftingV7.roll_drop(logic.current_area, boss_mode, rng)
		if int(drop.get("amount", 0)) > 0:
			CraftingV7.grant_drop(crafting_state, logic.hero, drop)
			_drop_note = "Found: %s ×%d" % [CraftingV7.material_name(String(drop.get("material", ""))), int(drop.get("amount", 0))]
			if int(drop.get("secondary_amount", 0)) > 0:
				_drop_note += "  ·  %s ×%d" % [CraftingV7.material_name(String(drop.get("secondary_material", ""))), int(drop.get("secondary_amount", 0))]
		_record_achievement({"type": "victory", "is_boss": boss_mode, "flawless": _battle_flawless, "gold": maxi(0, logic.hero_gold() - _pre_gold)})
		for _i in _crits_this_battle:
			_record_achievement({"type": "crit"})
		for _i in _potions_this_battle:
			_record_achievement({"type": "potion"})
		_record_achievement({"type": "level", "level": logic.hero_level()})
		_record_achievement({"type": "areas", "count": prog.state_dict().get("unlocked_areas", []).size()})
		var res := StoryV5.on_victory(story_state, _last_enemy_id, _prog_id(logic.current_area), StoryV5.BOSS_SHARD_DROP if boss_mode else StoryV5.SHARDS_PER_VICTORY, boss_mode)
		story_state = res["state"]
		for qid in res.get("completed", []):
			var claim := StoryV5.claim_reward(story_state, String(qid))
			story_state = claim["state"]
			if bool(claim.get("ok", false)):
				_record_achievement({"type": "quest_claim"})
				logic.hero = StoryV5.apply_reward_to_hero(logic.hero, claim.get("reward", {}))
				var q := StoryV5.quest_by_id(String(qid))
				_quest_notes.append("Quest complete: %s! Reward claimed." % String(q.get("title", qid)))
				_sfx("coin", -4.0)
		for qid in res.get("progressed", []):
			var q2 := StoryV5.quest_by_id(String(qid))
			_quest_notes.append("Quest: %s — %d/%d" % [String(q2.get("title", qid)), StoryV5.quest_progress_of(story_state, String(qid)), int(q2.get("count", 1))])
		# v7: Ember Fox joins after the harbor boss quest.
		if CompanionV7.should_unlock(story_state) and not bool(companion_state.get("unlocked", false)):
			var un := CompanionV7.unlock(companion_state)
			companion_state = un.get("state", companion_state)
			_quest_notes.append("The Ember Fox joins your party! Choose its gift in the Companion panel.")
			_record_achievement({"type": "companion_unlock"})
			_refresh_crit()
			_spawn_companion()
		if StoryV5.is_chapter2_complete(story_state):
			_record_achievement({"type": "chapter2_clear"})


func _on_mode_battle_finished() -> void:
	var won := logic.victory()
	match active_mode:
		"endless":
			endless_run = ModesV5.endless_advance(endless_run, won)
			if won:
				ModesV5.apply_between_waves(logic.hero, int(endless_run.get("last_cleared_wave", 1))) # mutates hero in place
				_mode_note = "Wave %d cleared! Score %d" % [int(endless_run.get("last_cleared_wave", 1)), int(endless_run.get("score", 0))]
			if won:
				_record_achievement({"type": "endless_wave", "wave": int(endless_run.get("last_cleared_wave", 0))})
			else:
				var rep := ModesV5.update_bests_report(modes_bests, {"mode": "endless", "wave": int(endless_run.get("waves_survived", 0)), "score": int(endless_run.get("score", 0))})
				modes_bests = rep["bests"]
				_mode_note = String(rep.get("message", ""))
		"daily":
			daily_run = ModesV5.daily_advance(daily_run, won)
			if bool(daily_run.get("finished", false)):
				if bool(daily_run.get("completed", false)):
					_record_achievement({"type": "daily_complete", "date": String(daily_run.get("date", "")), "perfect": int(daily_run.get("defeats", 0)) == 0})
				var rep2 := ModesV5.update_bests_report(modes_bests, {"mode": "daily", "date": String(daily_run.get("date", "")), "completed": bool(daily_run.get("completed", false)), "enemies_defeated": int(daily_run.get("enemies_defeated", 0)), "modifier": String(daily_run.get("modifier", ""))})
				modes_bests = rep2["bests"]
				_mode_note = String(rep2.get("message", ""))
			else:
				_mode_note = "Foe %d of %d defeated!" % [int(daily_run.get("enemies_defeated", 0)), ModesV5.DAILY_ENEMY_COUNT]
		"boss_rush":
			rush_run = ModesV5.boss_rush_advance(rush_run, won, Time.get_ticks_msec())
			if won and bool(rush_run.get("heal_between", false)):
				ModesV5.apply_boss_rush_heal(logic.hero) # mutates hero in place
				_mode_note = "Boss down! 50% HP restored."
			if bool(rush_run.get("finished", false)):
				if bool(rush_run.get("completed", false)):
					_record_achievement({"type": "boss_rush_clear"})
				var rep3 := ModesV5.update_bests_report(modes_bests, {"mode": "boss_rush", "completed": bool(rush_run.get("completed", false)), "time_ms": int(rush_run.get("final_time_ms", 0))})
				modes_bests = rep3["bests"]
				_mode_note = String(rep3.get("message", ""))
	_refresh_mode_hud()


# ---------------------------------------------------------------- v6 UX helpers
## Panel entrance: 180ms fade + gentle scale pop (reduce-flash safe: fade only).
func _show_panel_fx(panel: Control) -> void:
	if panel == null:
		return
	if panel.has_meta("v7_max_w"):
		_clamp_centered(panel, float(panel.get_meta("v7_max_w")), float(panel.get_meta("v7_max_h")))
	BattleFx.fade_transition(panel, true, 0.18)
	if a11y and a11y.reduce_flash:
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.97
	var tw := panel.create_tween()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _apply_a11y_to_panels() -> void:
	for p in [settings_panel, title_panel, result_panel, quest_panel, modes_panel, story_panel, ending_panel, custom_panel, levelup_panel, map_screen, shop_screen, hero_screen, pause_menu, tutorial_bar, craft_panel, ach_panel, companion_panel, import_panel]:
		if p and is_instance_valid(p):
			a11y.apply_to_control_tree(p as Control)


## Slim breadcrumb chip pinned top-right on full-screen screens.
func _attach_breadcrumb(screen: Control) -> void:
	if screen == null or screen.has_meta("v6_crumb"):
		_refresh_screen_breadcrumbs()
		return
	var chip := PanelContainer.new()
	chip.name = "ScreenBreadcrumb"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.07, 0.92)
	sb.border_color = Color(1.0, 0.75, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	chip.add_theme_stylebox_override("panel", sb)
	chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	chip.offset_left = -344
	chip.offset_right = -24
	chip.offset_top = 20
	chip.offset_bottom = 84
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.name = "CrumbLabel"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	chip.add_child(l)
	screen.add_child(chip)
	screen.set_meta("v6_crumb", chip)
	_refresh_screen_breadcrumbs()


func _refresh_screen_breadcrumbs() -> void:
	for scr in [map_screen, shop_screen, hero_screen]:
		if scr and is_instance_valid(scr) and scr.has_meta("v6_crumb"):
			var chip := scr.get_meta("v6_crumb") as Control
			var l := chip.find_child("CrumbLabel", true, false) as Label
			if l:
				# Shop header already shows gold/gems/shards: chip adds area+level.
				l.text = "%s · Lv %d" % [_area_display_name(stage_area), logic.hero_level()] if scr == shop_screen else "Gold %d · Gems %d · Lv %d" % [logic.hero_gold(), logic.hero_gems(), logic.hero_level()]


## First-visit: mark visited (clears NEW badge) + show the one-time tooltip.
func _mark_visited(screen: String) -> void:
	if not bool(visited_screens.get(screen, false)):
		visited_screens[screen] = true
		_save_settings()
	_show_tooltip(screen)


func _show_tooltip(screen: String) -> void:
	if bool(tooltips_seen.get(screen, false)):
		return
	var text := UxV6.tooltip_for(screen)
	if text == "":
		return
	if tooltip_panel == null or not is_instance_valid(tooltip_panel):
		tooltip_panel = PanelContainer.new()
		tooltip_panel.name = "TooltipPanel"
		tooltip_panel.anchor_left = 0.5
		tooltip_panel.anchor_right = 0.5
		tooltip_panel.anchor_top = 0.5
		tooltip_panel.anchor_bottom = 0.5
		tooltip_panel.set_meta("v7_max_w", 840.0)
		tooltip_panel.set_meta("v7_max_h", 640.0)
		_clamp_centered(tooltip_panel, 840.0, 640.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.1, 0.14, 0.98)
		sb.border_color = Color(1.0, 0.85, 0.3)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(18)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 22
		sb.content_margin_bottom = 22
		tooltip_panel.add_theme_stylebox_override("panel", sb)
		ui_layer.add_child(tooltip_panel)
	for c in tooltip_panel.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	tooltip_panel.add_child(vb)
	var t := Label.new()
	t.text = "TIP"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vb.add_child(t)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 38)
	vb.add_child(body)
	var got := Button.new()
	got.text = "Got it!"
	_style_btn(got, UxV6.COL_PRIMARY)
	got.pressed.connect(func() -> void:
		tooltips_seen[screen] = true
		_save_settings()
		tooltip_panel.visible = false
		_sfx("ui_confirm", -5.0))
	vb.add_child(got)
	tooltip_panel.visible = true
	ui_root.move_child(tooltip_panel, -1)
	_show_panel_fx(tooltip_panel)
	a11y.apply_to_control_tree(tooltip_panel)


## Toast: slides up above the action grid, auto-dismisses.
func _toast(text: String, color: Color = Color.WHITE) -> void:
	if ui_layer == null:
		return
	if toast_panel == null or not is_instance_valid(toast_panel):
		toast_panel = PanelContainer.new()
		toast_panel.name = "ToastPanel"
		toast_panel.anchor_left = 0.5
		toast_panel.anchor_right = 0.5
		toast_panel.anchor_top = 1.0
		toast_panel.anchor_bottom = 1.0
		toast_panel.offset_left = -460
		toast_panel.offset_right = 460
		toast_panel.offset_top = -1020
		toast_panel.offset_bottom = -880
		toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.09, 0.07, 0.96)
		sb.border_color = Color(1.0, 0.75, 0.3)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 24
		sb.content_margin_right = 24
		sb.content_margin_top = 16
		sb.content_margin_bottom = 16
		toast_panel.add_theme_stylebox_override("panel", sb)
		toast_label = Label.new()
		toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		toast_label.add_theme_font_size_override("font_size", 38)
		toast_panel.add_child(toast_label)
		ui_layer.add_child(toast_panel)
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", color)
	toast_panel.visible = true
	ui_root.move_child(toast_panel, -1)
	toast_panel.modulate.a = 0.0
	var tw := toast_panel.create_tween()
	tw.tween_property(toast_panel, "modulate:a", 1.0, 0.18)
	tw.tween_interval(2.4)
	tw.tween_property(toast_panel, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: toast_panel.visible = false)


## Hold/hover damage preview line.
func _show_preview(key: String) -> void:
	if preview_label == null or logic == null or logic.enemy.is_empty():
		return
	var pv := UxV6.damage_preview(key, logic.hero, logic.enemy, logic.critical_chance, logic.hero_chill_turns, logic.hero_shock_turns, logic.mode_crit_mult)
	preview_label.text = String(pv.get("text", ""))


# ---------------------------------------------------------------- tutorial
func _maybe_start_tutorial(force: bool = false) -> void:
	if tutorial == null:
		tutorial = UxV6.Tutorial.new()
	if tutorial.active:
		return
	if tutorial_done and not force:
		return
	if not battle_started or logic.battle_over() or active_mode != "":
		return
	tutorial.start()
	_refresh_tutorial()


func _refresh_tutorial() -> void:
	if tutorial == null or tutorial_bar == null:
		return
	if tutorial.is_done():
		tutorial_bar.visible = false
		_clear_tutorial_highlight()
		if not tutorial.skipped:
			tutorial_done = true
			_save_settings()
			_toast("Tutorial complete — you're ready, hero!", Color(0.6, 1.0, 0.75))
			_sfx("levelup", -5.0)
		return
	tutorial_bar.visible = true
	tutorial_prompt.text = tutorial.prompt()
	tutorial_progress.text = tutorial.progress_text()
	_highlight_tutorial_target()


func _skip_tutorial() -> void:
	if tutorial:
		tutorial.skip()
	tutorial_done = true
	_save_settings()
	if tutorial_bar:
		tutorial_bar.visible = false
	_clear_tutorial_highlight()
	_sfx("ui_back", -5.0)


func _highlight_tutorial_target() -> void:
	_clear_tutorial_highlight()
	var key := tutorial.target_action()
	if key == "potion" and not logic.can_use_potion():
		key = "defend"
	var b := buttons.get(key) as Button
	if b == null:
		return
	var sb := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	sb.border_color = Color(1.0, 0.85, 0.3)
	sb.set_border_width_all(6)
	b.add_theme_stylebox_override("normal", sb)
	b.set_meta("v6_tut_highlight", true)
	_tutorial_highlight_tween = b.create_tween().set_loops()
	_tutorial_highlight_tween.tween_property(b, "scale", Vector2.ONE * 1.04, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tutorial_highlight_tween.tween_property(b, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _clear_tutorial_highlight() -> void:
	if _tutorial_highlight_tween and _tutorial_highlight_tween.is_valid():
		_tutorial_highlight_tween.kill()
	for k in buttons:
		var b := buttons[k] as Button
		if b and b.has_meta("v6_tut_highlight"):
			b.remove_meta("v6_tut_highlight")
			b.scale = Vector2.ONE
			_style_btn(b, UxV6.BATTLE_COLORS.get(k, UxV6.COL_PRIMARY))


# ---------------------------------------------------------------- layout v6
func _apply_one_hand() -> void:
	if grid_spacer_l == null:
		return
	match one_hand:
		"left":
			grid_spacer_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			grid_spacer_l.custom_minimum_size = Vector2(0, 0)
			grid_spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			action_grid.custom_minimum_size = Vector2(680, 0)
			action_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if camera:
				camera.h_offset = -0.28
		"right":
			grid_spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid_spacer_r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			grid_spacer_r.custom_minimum_size = Vector2(0, 0)
			action_grid.custom_minimum_size = Vector2(680, 0)
			action_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if camera:
				camera.h_offset = 0.28
		_:
			grid_spacer_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			grid_spacer_r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			grid_spacer_l.custom_minimum_size = Vector2(0, 0)
			grid_spacer_r.custom_minimum_size = Vector2(0, 0)
			action_grid.custom_minimum_size = Vector2(0, 0)
			action_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if camera:
				camera.h_offset = 0.0


func _apply_orientation() -> void:
	match orientation:
		"landscape":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
		"auto":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
		_:
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)


## Landscape: 3-column grid, shorter buttons, tighter camera. Portrait restores.
func _apply_responsive_layout() -> void:
	if action_grid == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_landscape = vp.x > vp.y * 1.15
	var scale := a11y.text_scale() if a11y else 1.0
	if _landscape:
		action_grid.columns = 3
		for k in buttons:
			var b := buttons[k] as Button
			b.custom_minimum_size.y = 176.0 * scale
			b.add_theme_font_size_override("font_size", int(round(48.0 * scale)))
		log_label.custom_minimum_size = Vector2(0, 120)
		cam_base_pos = Vector3(0.0, 2.2, 7.8)
		cam_look = Vector3(0.0, 0.8, 0.0)
	else:
		action_grid.columns = 2
		for k in buttons:
			var b := buttons[k] as Button
			b.custom_minimum_size.y = UxV6.BATTLE_BTN_H * scale
			b.add_theme_font_size_override("font_size", int(round(float(UxV6.BATTLE_BTN_FONT) * scale)))
		log_label.custom_minimum_size = Vector2(0, 190)
		cam_base_pos = Vector3(0.0, 2.55, 9.6)
		cam_look = Vector3(0.0, 0.15, 0.0)


func _show_quit_confirm() -> void:
	if quit_confirm == null or not is_instance_valid(quit_confirm):
		quit_confirm = PanelContainer.new()
		quit_confirm.name = "QuitConfirm"
		quit_confirm.anchor_left = 0.5
		quit_confirm.anchor_right = 0.5
		quit_confirm.anchor_top = 0.5
		quit_confirm.anchor_bottom = 0.5
		quit_confirm.set_meta("v7_max_w", 840.0)
		quit_confirm.set_meta("v7_max_h", 680.0)
		_clamp_centered(quit_confirm, 840.0, 680.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.09, 0.07, 0.98)
		sb.border_color = Color(1.0, 0.75, 0.3)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(18)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 22
		sb.content_margin_bottom = 22
		quit_confirm.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 18)
		quit_confirm.add_child(vb)
		var t := Label.new()
		t.text = "Quit Ember Quest?"
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 52)
		vb.add_child(t)
		var yes := Button.new()
		yes.text = "Yes, Quit"
		_style_btn(yes, Color(0.72, 0.18, 0.08))
		yes.pressed.connect(func() -> void: get_tree().quit())
		vb.add_child(yes)
		var no := Button.new()
		no.text = "Keep Playing"
		_style_btn(no, UxV6.COL_PRIMARY)
		no.pressed.connect(func() -> void:
			quit_confirm.visible = false
			_sfx("ui_back", -5.0))
		vb.add_child(no)
		ui_layer.add_child(quit_confirm)
	quit_confirm.visible = true
	_show_panel_fx(quit_confirm)
