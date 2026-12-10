extends SceneTree

# Preload (not the global class name) so the test runs even before the
# project has generated its global script class cache.
const MV5 := preload("music_v5.gd")

## Headless tests for v5 per-area music (music_v5.gd):
## area->track mapping for all 5 areas in both id dialects
## (GameLogic "caves"/"ridge" and Progression "caves"/"peak"),
## boss override, map/title contexts, unknown-area fallback,
## on-disk existence of every mapped file, stream loading, and a
## crossfade/duck smoke test on a live node.
## Run:  ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v5_music.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_area_mapping()
	_test_aliases_and_fallback()
	_test_boss_and_contexts()
	_test_files_exist_and_load()
	_test_distinct_tracks()
	call_deferred("_test_node_smoke")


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


func _test_area_mapping() -> void:
	# Canonical keys (task spec: glade, cavern, frost, peak, citadel).
	check_eq(MV5.track_for_area("glade"), "res://assets/audio/music_battle.ogg", "glade -> music_battle")
	check_eq(MV5.track_for_area("cavern"), "res://assets/audio/music_cavern.ogg", "cavern -> music_cavern")
	check_eq(MV5.track_for_area("frost"), "res://assets/audio/music_frost.ogg", "frost -> music_frost")
	check_eq(MV5.track_for_area("peak"), "res://assets/audio/music_peak.ogg", "peak -> music_peak")
	check_eq(MV5.track_for_area("citadel"), "res://assets/audio/music_citadel.ogg", "citadel -> music_citadel")
	# GameLogic/battle.gd dialect.
	check_eq(MV5.track_for_area("caves"), "res://assets/audio/music_cavern.ogg", "caves -> music_cavern")
	check_eq(MV5.track_for_area("ridge"), "res://assets/audio/music_peak.ogg", "ridge -> music_peak")
	# Case/whitespace tolerance.
	check_eq(MV5.track_for_area(" Frost "), "res://assets/audio/music_frost.ogg", "' Frost ' -> music_frost")
	check_eq(MV5.track_key_for_area("ridge"), "peak", "ridge key is peak")
	check_eq(MV5.track_key_for_area("caves"), "cavern", "caves key is cavern")


func _test_aliases_and_fallback() -> void:
	check_eq(MV5.normalize_area_id("caves"), "cavern", "normalize caves")
	check_eq(MV5.normalize_area_id("ridge"), "peak", "normalize ridge")
	check_eq(MV5.normalize_area_id("glade"), "glade", "normalize glade passthrough")
	check_eq(MV5.track_for_area("no_such_area"), "res://assets/audio/music_battle.ogg", "unknown area falls back to glade loop")
	check_eq(MV5.track_for_area(""), "res://assets/audio/music_battle.ogg", "empty area falls back to glade loop")


func _test_boss_and_contexts() -> void:
	for area in ["glade", "caves", "frost", "ridge", "citadel"]:
		check_eq(MV5.track_for_area(area, true), "res://assets/audio/music_boss.ogg", "boss override in %s" % area)
	check_eq(MV5.track_for_context("title"), "res://assets/audio/music_title.ogg", "title context")
	check_eq(MV5.track_for_context("map"), "res://assets/audio/music_map.ogg", "map context")
	check_eq(MV5.track_for_context("boss"), "res://assets/audio/music_boss.ogg", "boss context")
	check_eq(MV5.track_for_context("frost"), "res://assets/audio/music_frost.ogg", "area as context")
	check_eq(MV5.all_track_keys().size(), 11, "11 track keys (8 areas + boss + map + title, v7)")


func _test_files_exist_and_load() -> void:
	for path in MV5.all_track_paths():
		check(FileAccess.file_exists(path), "file exists: %s" % path)
		check(ResourceLoader.exists(path), "resource exists: %s" % path)
		var stream := load(path)
		check(stream is AudioStream, "loads as AudioStream: %s" % path)
	# Every area's mapped path must exist too (not just the table values).
	for area in ["glade", "caves", "cavern", "frost", "ridge", "peak", "citadel"]:
		check(FileAccess.file_exists(MV5.track_for_area(area)), "area file exists: %s" % area)
	check(FileAccess.file_exists(MV5.track_for_area("glade", true)), "boss file exists")


func _test_distinct_tracks() -> void:
	var seen := {}
	for key in MV5.all_track_keys():
		var path: String = MV5.TRACK_PATHS[key]
		check(not seen.has(path), "distinct path for key %s" % key)
		seen[path] = key
	check(MV5.track_for_area("frost") != MV5.track_for_area("glade"), "frost differs from glade")
	check(MV5.track_for_area("peak") != MV5.track_for_area("citadel"), "peak differs from citadel")
	check(MV5.track_for_context("map") != MV5.track_for_context("title"), "map differs from title")


func _test_node_smoke() -> void:
	var music: Node = MV5.new()
	root.add_child(music)
	await process_frame
	music.crossfade_for_area("ridge")
	check_eq(music.current_track_key(), "peak", "node: ridge crossfades to peak")
	check_eq(music.current_track_path(), "res://assets/audio/music_peak.ogg", "node: peak path")
	music.crossfade_for_area("frost", true)
	check_eq(music.current_track_key(), "boss", "node: boss override")
	music.play_map()
	check_eq(music.current_track_key(), "map", "node: map")
	music.play_title()
	check_eq(music.current_track_key(), "title", "node: title")
	music.duck_for_jingle()
	check(true, "node: duck_for_jingle no crash")
	await create_timer(0.2).timeout
	music.stop_music(0.1)
	check_eq(music.current_track_key(), "", "node: stop clears key")
	music.queue_free()
	print("TEST_V5_MUSIC: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
