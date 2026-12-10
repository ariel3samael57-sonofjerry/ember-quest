extends Node
class_name MusicV5

## Ember Quest v5 — per-area music selection + crossfade helper.
##
## Every area gets its own battle loop (v3 shipped only glade/cavern):
##   glade   -> music_battle.ogg   (v3 original)
##   cavern  -> music_cavern.ogg   (v3 original)
##   frost   -> music_frost.ogg    (v5: battle +2st, slower, icy echo)
##   peak    -> music_peak.ogg     (v5: battle -3st, bass-heavy, faster)
##   citadel -> music_citadel.ogg  (v5: cavern -5st, dark, slow)
##   boss    -> music_boss.ogg     (v5: battle x1.15 + low pulse train)
##   map     -> music_map.ogg      (v5: calm title variant)
##   title   -> music_title.ogg    (v3 original)
## v7 Chapter 2:
##   harbor  -> music_harbor.ogg   (battle -2st, slow, watery echo)
##   library -> music_library.ogg  (title -4st, dusty, slow)
##   summit  -> music_summit.ogg   (battle +4st, bright, spacious echo)
##
## Area-id dialects: GameLogic/battle.gd use "caves" and "ridge";
## Progression/MapScreen use "caves" and "peak". Both are accepted
## everywhere ("cavern" too) via normalize_area_id().
##
## Usage (battle.gd keeps ownership of buses/volumes):
##   var music := MusicV5.new()
##   add_child(music)
##   music.crossfade_for_area(stage_area, boss_mode)  # battle start
##   music.play_title()                               # title screen
##   music.play_map()                                 # map open
##   music.duck_for_jingle()                          # victory/defeat
##
## The mapping functions are static and pure so headless tests can
## verify them without a scene tree (see test_v5_music.gd).
## Crossfade mirrors battle.gd's v3 _play_music(): two players,
## 1.0 s parallel tween on volume_db down to a -40 dB floor.

const AUDIO_DIR := "res://assets/audio/"
const FADE_FLOOR_DB := -40.0
const DEFAULT_FADE_S := 1.0

## Track key -> stream path. Keys are the canonical music contexts.
const TRACK_PATHS := {
	"glade": "res://assets/audio/music_battle.ogg",
	"cavern": "res://assets/audio/music_cavern.ogg",
	"frost": "res://assets/audio/music_frost.ogg",
	"peak": "res://assets/audio/music_peak.ogg",
	"citadel": "res://assets/audio/music_citadel.ogg",
	"harbor": "res://assets/audio/music_harbor.ogg",
	"library": "res://assets/audio/music_library.ogg",
	"summit": "res://assets/audio/music_summit.ogg",
	"boss": "res://assets/audio/music_boss.ogg",
	"map": "res://assets/audio/music_map.ogg",
	"title": "res://assets/audio/music_title.ogg",
}

## Canonical area id -> track key (boss handled separately).
const AREA_TRACK_KEYS := {
	"glade": "glade",
	"cavern": "cavern",
	"frost": "frost",
	"peak": "peak",
	"citadel": "citadel",
	"harbor": "harbor",
	"library": "library",
	"summit": "summit",
}

## Non-canonical area ids seen across GameLogic / Progression / MapScreen.
const AREA_ALIASES := {
	"caves": "cavern",
	"cave": "cavern",
	"ridge": "peak",
	"ember_peak": "peak",
	"frost_hollow": "frost",
	"obsidian_citadel": "citadel",
	"ashen_glade": "glade",
}

## Default playback level per track key (battle.gd used -13 battle / -10 title).
const TRACK_DEFAULT_DB := {
	"glade": -13.0,
	"cavern": -13.0,
	"frost": -13.0,
	"peak": -13.0,
	"citadel": -13.0,
	"harbor": -13.0,
	"library": -13.0,
	"summit": -13.0,
	"boss": -12.0,
	"map": -14.0,
	"title": -10.0,
}


# ---------------------------------------------------------------------------
# Pure mapping (static, headless-testable)
# ---------------------------------------------------------------------------

## Canonical area id for any dialect: "caves"->"cavern", "ridge"->"peak".
## Unknown ids pass through lowercased so callers can still log them.
static func normalize_area_id(area_id: String) -> String:
	var id := area_id.strip_edges().to_lower()
	return String(AREA_ALIASES.get(id, id))


## Track key for an area. Boss fights always use the boss loop,
## whatever the area. Unknown areas fall back to the glade loop.
static func track_key_for_area(area_id: String, is_boss: bool = false) -> String:
	if is_boss:
		return "boss"
	return String(AREA_TRACK_KEYS.get(normalize_area_id(area_id), "glade"))


## Stream path (res://...) for an area's battle music.
static func track_for_area(area_id: String, is_boss: bool = false) -> String:
	return String(TRACK_PATHS[track_key_for_area(area_id, is_boss)])


## Stream path for a non-battle context: "title" or "map".
## Anything else is treated as an area id (non-boss).
static func track_for_context(context: String) -> String:
	var ctx := context.strip_edges().to_lower()
	if TRACK_PATHS.has(ctx):
		return String(TRACK_PATHS[ctx])
	return track_for_area(ctx, false)


static func all_track_keys() -> Array:
	return TRACK_PATHS.keys()


static func all_track_paths() -> Array:
	return TRACK_PATHS.values()


static func default_db_for_key(track_key: String) -> float:
	return float(TRACK_DEFAULT_DB.get(track_key, -13.0))


# ---------------------------------------------------------------------------
# Playback (instance; add as a child node)
# ---------------------------------------------------------------------------

var bus_name := "Music"
var base_db := -13.0

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _active_b := false
var _current_key := ""
var _current_path := ""
var _streams: Dictionary = {}
var _fade_tween: Tween
var _duck_tween: Tween


func _ready() -> void:
	_ensure_players()


func _ensure_players() -> void:
	if _player_a != null:
		return
	_player_a = AudioStreamPlayer.new()
	_player_a.bus = bus_name
	add_child(_player_a)
	_player_b = AudioStreamPlayer.new()
	_player_b.bus = bus_name
	add_child(_player_b)


func _active_player() -> AudioStreamPlayer:
	_ensure_players()
	return _player_b if _active_b else _player_a


func _idle_player() -> AudioStreamPlayer:
	_ensure_players()
	return _player_a if _active_b else _player_b


func current_track_key() -> String:
	return _current_key


func current_track_path() -> String:
	return _current_path


func is_playing() -> bool:
	return _current_key != "" and _active_player().playing


## Load (and cache) a track stream with looping enabled, matching
## battle.gd's v3 loop setup. Returns null if the file is missing.
func load_stream(track_key: String) -> AudioStream:
	if _streams.has(track_key):
		return _streams[track_key]
	var path := String(TRACK_PATHS.get(track_key, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		return null
	_enable_loop(stream)
	_streams[track_key] = stream
	return stream


static func _enable_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		return
	# OggVorbis loop API varies by version; set whichever exists
	# (same approach as battle.gd). The .import files also set loop=true.
	var props: Array[String] = []
	for pr in stream.get_property_list():
		props.append(String(pr["name"]))
	if props.has("loop_mode"):
		stream.set("loop_mode", 1)
	elif props.has("loop"):
		stream.set("loop", true)


## Crossfade to a track key ("glade", "frost", "boss", "map", ...).
## No-op if that track is already playing. vol_db < -80 means
## "use the track's default level".
func crossfade_to(track_key: String, fade_s: float = DEFAULT_FADE_S, vol_db: float = -999.0) -> void:
	var stream := load_stream(track_key)
	if stream == null:
		push_warning("MusicV5: missing track '%s'" % track_key)
		return
	if vol_db <= -80.0:
		vol_db = default_db_for_key(track_key)
	var cur := _active_player()
	if _current_key == track_key and cur.stream == stream and cur.playing:
		base_db = vol_db
		return
	_current_key = track_key
	_current_path = String(TRACK_PATHS[track_key])
	base_db = vol_db
	var nxt := _idle_player()
	nxt.stream = stream
	if not is_inside_tree():
		# Headless construction / pre-tree setup: assign state only.
		# play() and tweens need the tree; the next in-tree call fades.
		nxt.volume_db = vol_db
		_active_b = not _active_b
		return
	nxt.volume_db = FADE_FLOOR_DB
	nxt.play()
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(nxt, "volume_db", vol_db, fade_s)
	if cur.playing:
		tw.tween_property(cur, "volume_db", FADE_FLOOR_DB, fade_s)
		tw.chain().tween_callback(cur.stop)
	_fade_tween = tw
	_active_b = not _active_b


## Crossfade to an area's battle loop (boss loop when is_boss).
## Accepts either area-id dialect ("ridge" and "peak" both work).
func crossfade_for_area(area_id: String, is_boss: bool = false, fade_s: float = DEFAULT_FADE_S) -> void:
	crossfade_to(track_key_for_area(area_id, is_boss), fade_s)


func play_title(fade_s: float = DEFAULT_FADE_S) -> void:
	crossfade_to("title", fade_s)


func play_map(fade_s: float = DEFAULT_FADE_S) -> void:
	crossfade_to("map", fade_s)


func play_boss(fade_s: float = DEFAULT_FADE_S) -> void:
	crossfade_to("boss", fade_s)


## Dip the music under a victory/defeat jingle, then restore.
## Mirrors battle.gd's _duck_music_for_jingle() timings.
func duck_for_jingle(duck_db: float = -12.0, hold_s: float = 1.6) -> void:
	if not is_inside_tree():
		return
	var cur := _active_player()
	if not cur.playing:
		return
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	var tw := create_tween()
	tw.tween_property(cur, "volume_db", base_db + duck_db, 0.15)
	tw.tween_interval(hold_s)
	tw.tween_property(cur, "volume_db", base_db, 0.6)
	_duck_tween = tw


## Fade the music out and stop. Clears the current-track state.
func stop_music(fade_s: float = 0.5) -> void:
	_current_key = ""
	_current_path = ""
	if not is_inside_tree():
		return
	var cur := _active_player()
	if not cur.playing:
		return
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	var tw := create_tween()
	tw.tween_property(cur, "volume_db", FADE_FLOOR_DB, fade_s)
	tw.tween_callback(cur.stop)
	_fade_tween = tw
