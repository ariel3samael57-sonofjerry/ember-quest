extends RefCounted
class_name SaveTransferV7

## Ember Quest v7 — SAVE EXPORT / IMPORT (pure logic + one user:// file).
## Lets a player move a save between devices (or back it up) as JSON
## text: a file in user://, or the clipboard on Android.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
##   SaveTransferV7.write_export(save_dict)        -> {ok, path, error}
##   SaveTransferV7.read_import_file()             -> {ok, save, error}
##   SaveTransferV7.clipboard_text(save_dict)      -> String (share/copy)
##   SaveTransferV7.import_string(pasted_text)     -> {ok, save, error}
##   SaveTransferV7.summary(save_dict)             -> one-line preview
##
## Flow: settings "Export Save" -> write_export(Prog.serialize(...))
## (and/or DisplayServer.clipboard_set(clipboard_text(...)) on Android);
## "Import Save" -> read_import_file() / import_string(clipboard text),
## show summary(res.save) behind an import_confirm prompt, and only on
## confirm hand res.save to Prog.deserialize() and persist it.
##
## Import is fail-closed and never throws: malformed JSON, a wrong
## format tag, a save version outside 1..MAX_VERSION, or a missing /
## shapeless "hero" all return {ok: false, save: {}, error: <reason>}
## and leave the caller's current save untouched. Validation is a
## shape gate only — field-level cleanup stays with Prog.deserialize()
## (hero normalization, unlock cleaning, v3 migration), so an accepted
## import is always fed through deserialize before play resumes.

const Prog := preload("progression.gd")

## Where write_export() puts the export and read_import_file() reads it.
const EXPORT_PATH := "user://emberquest_save_export.json"
## Wrapper tag identifying an Ember Quest save export.
const FORMAT := "emberquest-save"
## Save-schema versions this build can import (1 = legacy v3 prototype
## saves, 5 = current Prog.SAVE_VERSION, 6 = headroom for the v6/v7
## schema bump). Anything newer is rejected, never half-loaded.
const MAX_VERSION := 6
const MIN_VERSION := 1
## Sanity cap on pasted/imported text (real saves are a few KB).
const MAX_IMPORT_CHARS := 4000000


## Pretty-printed export wrapper around `save`:
## {"format", "version", "exported_at", "save"}.
static func export_string(save: Dictionary) -> String:
	var wrapper := {
		"format": FORMAT,
		"version": int(save.get("version", 1)),
		"exported_at": Time.get_datetime_string_from_system(),
		"save": save,
	}
	return JSON.stringify(wrapper, "\t")


## The same text as export_string(), for the clipboard share path
## (battle.gd pairs this with DisplayServer.clipboard_set/get).
static func clipboard_text(save: Dictionary) -> String:
	return export_string(save)


## Parse + validate imported text. Accepts an export wrapper OR a bare
## save Dictionary (e.g. a raw save file's contents pasted in).
## Returns {ok: bool, save: Dictionary, error: String}; never throws.
static func import_string(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return _fail("Save text is empty.")
	if text.length() > MAX_IMPORT_CHARS:
		return _fail("Save text is too large (%d characters)." % text.length())
	var json := JSON.new()
	if json.parse(text) != OK:
		return _fail("Not valid JSON (line %d: %s)." % [json.get_error_line(), json.get_error_message()])
	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		return _fail("Save must be a JSON object.")
	var root: Dictionary = parsed
	var candidate: Dictionary
	if root.has("format") or root.has("save"):
		# Export wrapper: tag must match, wrapper version must be in
		# range (a newer wrapper may carry fields we cannot read), and
		# the nested save must actually be there.
		var fmt := String(root.get("format", ""))
		if fmt != FORMAT:
			return _fail("Not an Ember Quest save export (format \"%s\")." % fmt)
		if root.has("version"):
			var wrapper_version := _version_of(root["version"])
			if wrapper_version < MIN_VERSION or wrapper_version > MAX_VERSION:
				return _fail("Unsupported export version %s (supported %d-%d)." % [str(root["version"]), MIN_VERSION, MAX_VERSION])
		if not (root.get("save") is Dictionary):
			return _fail("Export is missing its \"save\" object.")
		candidate = root["save"]
	else:
		candidate = root
	var problem := _validate_save(candidate)
	if problem != "":
		return _fail(problem)
	return {"ok": true, "save": candidate.duplicate(true), "error": ""}


## Write export_string(save) to EXPORT_PATH. -> {ok, path, error}
static func write_export(save: Dictionary) -> Dictionary:
	var file := FileAccess.open(EXPORT_PATH, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "path": EXPORT_PATH,
			"error": "Could not open %s for writing: %s" % [EXPORT_PATH, error_string(FileAccess.get_open_error())]}
	file.store_string(export_string(save))
	file.close()
	return {"ok": true, "path": EXPORT_PATH, "error": ""}


## Read + import a file (EXPORT_PATH by default). Same shape as
## import_string(); a missing/unreadable file is a clean {ok: false}.
static func read_import_file(path: String = EXPORT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _fail("No save export file found at %s." % path)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fail("Could not open %s: %s" % [path, error_string(FileAccess.get_open_error())])
	var text := file.get_as_text()
	file.close()
	return import_string(text)


## One-line preview for the import-confirm dialog, e.g.
## "Ash Lv 12 · Gold 340 · Areas 3/8". Tolerates sparse/corrupt saves:
## missing hero fields default (Hero / Lv 1 / Gold 0) and the Areas
## segment appears only when an unlocked_areas list is present
## (progression.unlocked_areas, or a top-level one). Area ids are
## normalized (ridge -> peak), de-duplicated, and unknown ids ignored;
## the denominator is Prog.AREA_ORDER.size() so it tracks the game.
static func summary(save: Dictionary) -> String:
	var hero: Dictionary = save.get("hero", {}) if save.get("hero", {}) is Dictionary else {}
	var hero_name := String(hero.get("name", "")).strip_edges()
	if hero_name == "":
		hero_name = "Hero"
	var level := maxi(_as_int(hero.get("level", 1), 1), 1)
	var gold := maxi(_as_int(hero.get("gold", 0), 0), 0)
	var line := "%s Lv %d · Gold %d" % [hero_name, level, gold]
	var unlocks: Variant = null
	var prog: Variant = save.get("progression", null)
	if prog is Dictionary and (prog as Dictionary).has("unlocked_areas"):
		unlocks = (prog as Dictionary)["unlocked_areas"]
	elif save.has("unlocked_areas"):
		unlocks = save["unlocked_areas"]
	if unlocks is Array:
		var seen := {}
		for area_id in unlocks:
			var normalized := Prog.normalize_area_id(String(area_id))
			if Prog.AREA_ORDER.has(normalized):
				seen[normalized] = true
		line += " · Areas %d/%d" % [seen.size(), Prog.AREA_ORDER.size()]
	return line


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

static func _fail(message: String) -> Dictionary:
	return {"ok": false, "save": {}, "error": message}


## Integral version value, or -1 when the Variant is not a whole number.
## JSON numbers arrive as floats, so 5.0 is a valid version 5; 5.5, "5",
## true, and null are not.
static func _version_of(value: Variant) -> int:
	if value is int:
		return int(value)
	if value is float and float(value) == floor(float(value)):
		return int(value)
	return -1


## "" when `save` passes the import shape gate, else the rejection
## reason. Gate: version int in 1..MAX_VERSION; "hero" a Dictionary
## with a non-empty String name and a whole-number level >= 1.
static func _validate_save(save: Dictionary) -> String:
	if not save.has("version"):
		return "Save is missing its \"version\"."
	var version := _version_of(save["version"])
	if version < 0:
		return "Save \"version\" must be a whole number."
	if version < MIN_VERSION or version > MAX_VERSION:
		return "Unsupported save version %d (supported %d-%d)." % [version, MIN_VERSION, MAX_VERSION]
	if not save.has("hero"):
		return "Save is missing its \"hero\"."
	if not (save["hero"] is Dictionary):
		return "Save \"hero\" must be an object."
	var hero: Dictionary = save["hero"]
	if not (hero.get("name") is String) or String(hero["name"]).strip_edges() == "":
		return "Save hero is missing a name."
	var level := _version_of(hero.get("level"))
	if level < 1:
		return "Save hero is missing a valid level."
	return ""


## Tolerant int coercion for display fields (ints, floats, numeric
## strings); anything else yields `fallback`.
static func _as_int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		return int(value)
	if value is String and String(value).is_valid_int():
		return int(value)
	return fallback
