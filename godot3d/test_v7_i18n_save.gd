extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const I18n := preload("i18n_v7.gd")
const Transfer := preload("save_transfer_v7.gd")
const GL := preload("game_logic.gd")
const Prog := preload("progression.gd")

## Headless tests for Ember Quest v7 i18n (i18n_v7.gd) and save
## transfer (save_transfer_v7.gd): EN/ES key + placeholder parity,
## fallback chain, trf formatting, language normalization, export /
## import round-trip (wrapper and bare), rejection of garbage / wrong
## versions / shapeless heroes, file export, and summary tolerance.
## Run:  godot --headless -s res://test_v7_i18n_save.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v7_i18n_save.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_i18n_coverage()
	_test_i18n_fallback_and_format()
	_test_normalize_lang()
	_test_export_shape()
	_test_roundtrip()
	_test_bare_save_import()
	_test_import_rejections()
	_test_file_export()
	_test_summary()
	print("TEST_V7_I18N_SAVE: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func check(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", name)


func check_eq(actual: Variant, expected: Variant, name: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s — expected %s, got %s" % [name, str(expected), str(actual)])


# ---------------------------------------------------------------------------
# i18n
# ---------------------------------------------------------------------------

func _specifiers(text: String) -> int:
	return text.count("%d") + text.count("%s")


func _test_i18n_coverage() -> void:
	check_eq(I18n.DEFAULT_LANG, "en", "i18n: default lang is en")
	check(I18n.LANGS.has("en") and I18n.LANGS.has("es"), "i18n: LANGS lists en + es")
	check_eq(String(I18n.LANGS["es"]), "Español", "i18n: es display name")
	var all_keys := I18n.keys()
	check(all_keys.size() >= 90, "i18n: at least 90 keys (got %d)" % all_keys.size())
	check_eq(I18n.missing_keys("es"), [], "i18n: es has zero missing keys")
	check_eq(I18n.extra_keys("es"), [], "i18n: es has zero stale extra keys")
	check_eq(I18n.missing_keys("en"), [], "i18n: en misses nothing from itself")

	# Every key named in the v7 spec exists.
	var required := [
		"attack", "quick_strike", "fireburst", "evasive_roll", "defend",
		"potion", "elixir", "greater_potion", "revive_feather",
		"map", "shop", "hero", "quests", "modes", "settings",
		"achievements", "crafting", "companion",
		"gold", "gems", "level", "hp", "xp", "area", "speed", "sound",
		"auto", "pause", "resume", "quit_to_map", "back", "close", "done",
		"claim", "buy", "sell", "craft", "forge", "locked", "unlocked",
		"victory", "defeat", "wave", "score", "best", "daily_challenge",
		"endless", "boss_rush", "language", "export_save", "import_save",
		"save_exported", "save_imported", "import_confirm",
		"tutorial_skip", "hold_to_preview", "will_strike", "dmg_suffix",
		"hp_full", "new_game", "continue_game", "chapter", "chapter2_title",
		"area_glade", "area_caves", "area_frost", "area_peak", "area_citadel",
		"area_harbor", "area_library", "area_summit",
	]
	for key in required:
		check(all_keys.has(key), "i18n: required key present: %s" % key)

	# No blank strings anywhere; ES keeps EN's %s/%d specifiers per key
	# (same count, so trf argument order is language-independent).
	var en: Dictionary = I18n.STRINGS["en"]
	var es: Dictionary = I18n.STRINGS["es"]
	check_eq(es.size(), en.size(), "i18n: es table size equals en table size")
	for key in all_keys:
		check(String(en[key]).strip_edges() != "", "i18n: en[%s] non-empty" % key)
		check(String(es[key]).strip_edges() != "", "i18n: es[%s] non-empty" % key)
		check_eq(_specifiers(String(es[key])), _specifiers(String(en[key])),
			"i18n: placeholder parity for %s" % key)
	# Spanish is a real translation, not a copy of English. Only these
	# keys may legitimately read identically in both languages.
	var identical_allowed := ["app_title", "elixir", "no"]
	for key in all_keys:
		if String(es[key]) == String(en[key]):
			check(identical_allowed.has(key), "i18n: es[%s] is translated (not an English copy)" % key)
	check_eq(I18n.tr_key("attack", "en"), "Attack", "i18n: en attack")
	check_eq(I18n.tr_key("attack", "es"), "Ataque", "i18n: es attack")
	check_eq(I18n.tr_key("will_strike", "en"), "Will strike for about %d", "i18n: will_strike template")


func _test_i18n_fallback_and_format() -> void:
	# Unknown key falls back to the key itself (never blank).
	check_eq(I18n.tr_key("no_such_key_xyz", "es"), "no_such_key_xyz", "fallback: unknown key returns key")
	check_eq(I18n.tr_key("no_such_key_xyz", "en"), "no_such_key_xyz", "fallback: unknown key returns key (en)")
	# Unknown language normalizes to en, so it reads English text.
	check_eq(I18n.tr_key("attack", "fr"), "Attack", "fallback: unsupported lang reads en")
	check_eq(I18n.tr_key("attack", "de_DE"), "Attack", "fallback: unsupported locale reads en")
	# Locale forms of Spanish resolve to the es table.
	check_eq(I18n.tr_key("attack", "es-MX"), "Ataque", "fallback: es-MX reads es")
	check_eq(I18n.tr_key("attack", "ES"), "Ataque", "fallback: ES reads es")
	# Default argument is English.
	check_eq(I18n.tr_key("defend"), "Defend", "fallback: default lang is en")

	# trf fills placeholders in both languages.
	check_eq(I18n.trf("will_strike", "en", [25]), "Will strike for about 25", "trf: en %d")
	check(I18n.trf("will_strike", "es", [25]).contains("25"), "trf: es %d filled")
	check_eq(I18n.trf("welcome_back", "en", ["Ash"]), "Welcome back, Ash", "trf: en %s")
	check_eq(I18n.trf("chapter", "es", [2]), "Capítulo 2", "trf: es chapter %d")
	check_eq(I18n.trf("score_label", "en", [120]), "Score: 120", "trf: score label")
	# No args / no placeholders: template passes through untouched.
	check_eq(I18n.trf("will_strike", "en", []), "Will strike for about %d", "trf: empty args keeps template")
	check_eq(I18n.trf("attack", "en", [99]), "Attack", "trf: args ignored without placeholders")
	check_eq(I18n.trf("no_such_key_xyz", "en", [1]), "no_such_key_xyz", "trf: unknown key passes through")


func _test_normalize_lang() -> void:
	check_eq(I18n.normalize_lang("en"), "en", "normalize: en")
	check_eq(I18n.normalize_lang("EN"), "en", "normalize: EN")
	check_eq(I18n.normalize_lang("en_US"), "en", "normalize: en_US")
	check_eq(I18n.normalize_lang("en-GB"), "en", "normalize: en-GB")
	check_eq(I18n.normalize_lang("English"), "en", "normalize: English")
	check_eq(I18n.normalize_lang("es"), "es", "normalize: es")
	check_eq(I18n.normalize_lang("es-MX"), "es", "normalize: es-MX")
	check_eq(I18n.normalize_lang("es_ES"), "es", "normalize: es_ES")
	check_eq(I18n.normalize_lang("Spanish"), "es", "normalize: Spanish")
	check_eq(I18n.normalize_lang("Español"), "es", "normalize: Español")
	check_eq(I18n.normalize_lang("  es  "), "es", "normalize: whitespace trimmed")
	check_eq(I18n.normalize_lang("fr"), "en", "normalize: unsupported -> en")
	check_eq(I18n.normalize_lang(""), "en", "normalize: empty -> en")
	check_eq(I18n.normalize_lang(null), "en", "normalize: null -> en")
	check_eq(I18n.normalize_lang(42), "en", "normalize: non-string -> en")


# ---------------------------------------------------------------------------
# Save transfer
# ---------------------------------------------------------------------------

func _sample_save() -> Dictionary:
	var hero := GL.make_hero()
	hero["name"] = "Ash"
	hero["level"] = 12
	hero["gold"] = 340
	hero["gems"] = 27
	hero["hp"] = 88
	hero["max_hp"] = 140
	hero["xp"] = 123
	var prog := Prog.new()
	prog.on_boss_victory("glade")
	prog.on_boss_victory("caves")
	return Prog.serialize(hero, prog.state_dict(), {}, 2, "frost")


func _test_export_shape() -> void:
	var save := _sample_save()
	var text := Transfer.export_string(save)
	check(text.contains("\n") and text.contains("\t"), "export: pretty-printed JSON")
	var parsed: Variant = JSON.parse_string(text)
	check(parsed is Dictionary, "export: wrapper parses to a Dictionary")
	if parsed is Dictionary:
		var wrapper: Dictionary = parsed
		check_eq(String(wrapper.get("format", "")), Transfer.FORMAT, "export: format tag")
		check_eq(int(wrapper.get("version", 0)), int(save["version"]), "export: wrapper version mirrors save")
		check(String(wrapper.get("exported_at", "")).length() >= 19, "export: exported_at timestamp present")
		check(wrapper.get("save") is Dictionary, "export: nested save present")
		check_eq(String(wrapper["save"]["hero"]["name"]), "Ash", "export: hero nested intact")
	# A save without a version exports as version 1 (legacy default).
	var bare := {"hero": {"name": "Ash", "level": 3}}
	var bare_parsed: Variant = JSON.parse_string(Transfer.export_string(bare))
	check(bare_parsed is Dictionary and int(bare_parsed["version"]) == 1, "export: missing version defaults to 1")
	# clipboard_text carries the same wrapper payload.
	var clip_parsed: Variant = JSON.parse_string(Transfer.clipboard_text(save))
	check(clip_parsed is Dictionary, "export: clipboard text parses")
	if clip_parsed is Dictionary:
		check_eq(String(clip_parsed["save"]["hero"]["name"]), "Ash", "export: clipboard carries the save")
		check_eq(int(clip_parsed["save"]["hero"]["level"]), 12, "export: clipboard hero level")


func _check_hero_equal(imported: Dictionary, source: Dictionary, label: String) -> void:
	var a: Dictionary = imported["hero"]
	var b: Dictionary = source["hero"]
	for field in ["name", "level", "gold", "gems", "hp", "max_hp", "xp", "attack", "defense", "potions", "shards"]:
		# Variant == is numeric across int/float: JSON returns 12.0 for
		# an exported 12, which is the same hero field value (and
		# Prog.deserialize re-coerces to int on the real load path).
		check_eq(a.get(field), b.get(field), "%s: hero.%s deep-equals" % [label, field])
	check_eq(int(imported["version"]), int(source["version"]), "%s: version preserved" % label)
	check_eq(imported["progression"]["unlocked_areas"], source["progression"]["unlocked_areas"],
		"%s: unlocked areas preserved" % label)
	check_eq(String(imported["current_area"]), String(source["current_area"]), "%s: current area preserved" % label)


func _test_roundtrip() -> void:
	var save := _sample_save()
	var res := Transfer.import_string(Transfer.export_string(save))
	check(bool(res["ok"]), "roundtrip: wrapper import ok")
	check_eq(String(res["error"]), "", "roundtrip: no error")
	if bool(res["ok"]):
		_check_hero_equal(res["save"], save, "roundtrip")
	# The imported save feeds Prog.deserialize cleanly (the real load path).
	if bool(res["ok"]):
		var loaded := Prog.deserialize(res["save"])
		check_eq(int(loaded["hero"]["level"]), 12, "roundtrip: deserialize keeps level")
		check_eq(int(loaded["hero"]["gold"]), 340, "roundtrip: deserialize keeps gold")
		check_eq(loaded["progression"]["unlocked_areas"], ["glade", "caves", "frost"],
			"roundtrip: deserialize keeps unlocks")
	# Version boundary: MAX_VERSION accepted.
	var v6 := _sample_save()
	v6["version"] = Transfer.MAX_VERSION
	check(bool(Transfer.import_string(JSON.stringify(v6))["ok"]), "roundtrip: version MAX_VERSION accepted")


func _test_bare_save_import() -> void:
	var save := _sample_save()
	var res := Transfer.import_string(JSON.stringify(save))
	check(bool(res["ok"]), "bare: bare save import ok")
	if bool(res["ok"]):
		_check_hero_equal(res["save"], save, "bare")
	# Surrounding whitespace (a sloppy paste) is tolerated by the parser.
	var padded := Transfer.import_string("  \n" + JSON.stringify(save) + "\n ")
	check(bool(padded["ok"]), "bare: whitespace-padded paste ok")


func _expect_reject(text: String, name: String) -> void:
	var res := Transfer.import_string(text)
	check(not bool(res["ok"]), "reject: %s" % name)
	check(String(res["error"]) != "", "reject: %s has an error message" % name)
	check((res["save"] as Dictionary).is_empty(), "reject: %s returns empty save" % name)


func _test_import_rejections() -> void:
	_expect_reject("", "empty text")
	_expect_reject("   \n ", "whitespace only")
	_expect_reject("not json {{{", "garbage text")
	_expect_reject("[1, 2, 3]", "JSON array, not object")
	_expect_reject("42", "JSON number, not object")
	_expect_reject("null", "JSON null")
	_expect_reject("{}", "empty object (no hero/version)")

	var save := _sample_save()
	# Version gate.
	var v99 := _sample_save()
	v99["version"] = 99
	_expect_reject(JSON.stringify(v99), "bare version 99")
	var v7 := _sample_save()
	v7["version"] = Transfer.MAX_VERSION + 1
	_expect_reject(JSON.stringify(v7), "bare version MAX+1")
	var v0 := _sample_save()
	v0["version"] = 0
	_expect_reject(JSON.stringify(v0), "bare version 0")
	var v_str := _sample_save()
	v_str["version"] = "five"
	_expect_reject(JSON.stringify(v_str), "string version")
	var v_missing := _sample_save()
	v_missing.erase("version")
	_expect_reject(JSON.stringify(v_missing), "missing version")
	# Wrapper-level version gate: newer wrapper around an old save.
	var wrapper99 := {"format": Transfer.FORMAT, "version": 99, "exported_at": "x", "save": save}
	_expect_reject(JSON.stringify(wrapper99), "wrapper version 99")
	# Wrapper shape.
	_expect_reject(JSON.stringify({"format": "other-game", "version": 5, "save": save}), "wrong format tag")
	_expect_reject(JSON.stringify({"format": Transfer.FORMAT, "version": 5}), "wrapper without save")
	_expect_reject(JSON.stringify({"format": Transfer.FORMAT, "version": 5, "save": "nope"}), "wrapper save not an object")
	# Hero gate.
	var no_hero := _sample_save()
	no_hero.erase("hero")
	_expect_reject(JSON.stringify(no_hero), "missing hero")
	var hero_str := _sample_save()
	hero_str["hero"] = "Ash"
	_expect_reject(JSON.stringify(hero_str), "hero not an object")
	var hero_no_name := _sample_save()
	hero_no_name["hero"] = {"level": 5}
	_expect_reject(JSON.stringify(hero_no_name), "hero missing name")
	var hero_blank_name := _sample_save()
	hero_blank_name["hero"] = {"name": "  ", "level": 5}
	_expect_reject(JSON.stringify(hero_blank_name), "hero blank name")
	var hero_no_level := _sample_save()
	hero_no_level["hero"] = {"name": "Ash"}
	_expect_reject(JSON.stringify(hero_no_level), "hero missing level")
	var hero_level0 := _sample_save()
	hero_level0["hero"] = {"name": "Ash", "level": 0}
	_expect_reject(JSON.stringify(hero_level0), "hero level 0")


func _test_file_export() -> void:
	var save := _sample_save()
	var written := Transfer.write_export(save)
	check(bool(written["ok"]), "file: write_export ok")
	check_eq(String(written["path"]), Transfer.EXPORT_PATH, "file: write path is EXPORT_PATH")
	check(FileAccess.file_exists(Transfer.EXPORT_PATH), "file: export file exists")
	var read := Transfer.read_import_file()
	check(bool(read["ok"]), "file: read_import_file ok")
	if bool(read["ok"]):
		_check_hero_equal(read["save"], save, "file")
	var missing := Transfer.read_import_file("user://emberquest_no_such_export.json")
	check(not bool(missing["ok"]), "file: missing file rejected")
	check(String(missing["error"]) != "", "file: missing file error message")
	# Clean up so the test leaves no stray export behind.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Transfer.EXPORT_PATH))
	check(not FileAccess.file_exists(Transfer.EXPORT_PATH), "file: cleanup removed export")


func _test_summary() -> void:
	# Denominator tracks progression.gd AREA_ORDER (8 areas in v7).
	var total: int = Prog.AREA_ORDER.size()
	check_eq(Transfer.summary(_sample_save()), "Ash Lv 12 · Gold 340 · Areas 3/%d" % total, "summary: full save")
	check_eq(Transfer.summary({}), "Hero Lv 1 · Gold 0", "summary: empty save tolerated")
	check_eq(Transfer.summary({"hero": {"name": "Ash", "level": 2}}), "Ash Lv 2 · Gold 0",
		"summary: hero-only save, no Areas segment")
	check_eq(Transfer.summary({"hero": {"name": "Ash", "level": 2, "gold": 50},
		"unlocked_areas": ["glade", "caves"]}), "Ash Lv 2 · Gold 50 · Areas 2/%d" % total,
		"summary: top-level unlocked_areas fallback")
	check_eq(Transfer.summary({"hero": {"name": "Ash", "level": 2},
		"progression": {"unlocked_areas": ["glade", "ridge", "peak", "bogus", "glade"]}}),
		"Ash Lv 2 · Gold 0 · Areas 2/%d" % total, "summary: aliases de-duplicated, bogus ids ignored")
	check_eq(Transfer.summary({"hero": "junk", "progression": 7}), "Hero Lv 1 · Gold 0",
		"summary: corrupt shapes tolerated")
	check_eq(Transfer.summary({"hero": {"name": "Emberlyn", "level": 9.0, "gold": "77"}}),
		"Emberlyn Lv 9 · Gold 77", "summary: JSON float/string numbers coerced")
	check_eq(Transfer.summary({"hero": {"name": "Ash", "level": 0, "gold": -5}}),
		"Ash Lv 1 · Gold 0", "summary: level/gold clamped sane")
