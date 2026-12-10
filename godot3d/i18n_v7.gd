extends RefCounted
class_name I18nV7

## Ember Quest v7 — INTERNATIONALIZATION (pure data + pure helpers).
## English is the source language; Spanish is a full translation.
## ES: machine translation, pending human review.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
##   I18nV7.tr_key("attack", lang)            -> localized String
##   I18nV7.trf("will_strike", lang, [25])    -> "%"-formatted String
##   I18nV7.normalize_lang(raw_setting)       -> "en" or "es" (safe)
##   I18nV7.LANGS                             -> {"en": "English", ...}
##   I18nV7.keys() / missing_keys(lang)       -> coverage checks (tests)
##
## Fallback chain in tr_key: requested lang -> "en" -> the key itself,
## so a missing translation can never blank out a button; worst case the
## player sees the English text, and a totally unknown key shows its id
## (visible in QA instead of silently empty).
##
## Placeholder contract: translations keep the same %s/%d specifiers, in
## the same order, as the English source. test_v7_i18n_save.gd enforces
## parity, so trf() call sites never need per-language argument juggling.
## Proper nouns (Ember Quest, Ash, area/enemy names) stay untranslated
## and are passed in as %s arguments by the caller.

const LANGS := {"en": "English", "es": "Español"}
const DEFAULT_LANG := "en"

## lang -> {key: text}. EN is the source of truth for the key set.
const STRINGS := {
	"en": {
		# --- Battle buttons ---
		"attack": "Attack",
		"quick_strike": "Quick Strike",
		"fireburst": "Fireburst",
		"evasive_roll": "Evasive Roll",
		"defend": "Defend",
		"potion": "Potion",
		"elixir": "Elixir",
		"greater_potion": "Greater Potion",
		"revive_feather": "Revive Feather",
		# --- Screens ---
		"map": "Map",
		"shop": "Shop",
		"hero": "Hero",
		"quests": "Quests",
		"modes": "Modes",
		"settings": "Settings",
		"achievements": "Achievements",
		"crafting": "Crafting",
		"companion": "Companion",
		# --- Stats & labels ---
		"gold": "Gold",
		"gems": "Gems",
		"level": "Level",
		"hp": "HP",
		"xp": "XP",
		"area": "Area",
		"defense": "Defense",
		"shards": "Shards",
		"victories": "Victories",
		"speed": "Speed",
		"sound": "Sound",
		"music": "Music",
		"volume": "Volume",
		"auto": "Auto",
		"on": "On",
		"off": "Off",
		# --- Common actions ---
		"pause": "Pause",
		"resume": "Resume",
		"quit_to_map": "Quit to Map",
		"back": "Back",
		"close": "Close",
		"done": "Done",
		"claim": "Claim",
		"buy": "Buy",
		"sell": "Sell",
		"craft": "Craft",
		"forge": "Forge",
		"equip": "Equip",
		"equipped": "Equipped",
		"upgrade": "Upgrade",
		"play": "Play",
		"next": "Next",
		"retry": "Retry",
		"cancel": "Cancel",
		"confirm": "Confirm",
		"yes": "Yes",
		"no": "No",
		# --- States & results ---
		"locked": "Locked",
		"unlocked": "Unlocked",
		"victory": "Victory",
		"defeat": "Defeat",
		"game_over": "Game Over",
		"ready": "Ready",
		"loading": "Loading...",
		# --- Battle text ---
		"enemy": "Enemy",
		"boss": "Boss",
		"boss_incoming": "BOSS: %s",
		"blocks_the_path": "A %s blocks the path.",
		"turn": "Turn %d",
		"critical": "CRITICAL!",
		"burn": "Burn",
		"chill": "Chill",
		"shock": "Shock",
		"enraged": "Enraged",
		"cooldown": "Cooldown: %d",
		"hold_to_preview": "Hold to preview",
		"will_strike": "Will strike for about %d",
		"will_heal": "Will heal about %d",
		"dmg_suffix": "dmg",
		"hp_full": "HP full",
		"level_up": "Level up! Level %d",
		"victory_gold": "+%d gold",
		"xp_gain": "+%d XP",
		# --- Modes & scores ---
		"wave": "Wave",
		"wave_label": "Wave %d",
		"waves_survived": "Waves survived: %d",
		"score": "Score",
		"score_label": "Score: %d",
		"best": "Best",
		"best_label": "Best: %d",
		"new_best": "New best!",
		"daily_challenge": "Daily Challenge",
		"endless": "Endless",
		"boss_rush": "Boss Rush",
		# --- Shop & crafting ---
		"price": "Price: %d",
		"owned": "Owned",
		"materials": "Materials",
		"reward": "Reward",
		"bond": "Bond",
		"not_enough_gold": "Not enough gold.",
		"not_enough_gems": "Not enough gems.",
		"unlock_hint": "Defeat the boss of %s to unlock.",
		"achievement_unlocked": "Achievement unlocked: %s",
		# --- Title & story ---
		"app_title": "Ember Quest",
		"new_game": "New Game",
		"continue_game": "Continue",
		"welcome_back": "Welcome back, %s",
		"chapter": "Chapter %d",
		"chapter1_title": "Chapter 1: Ashes of the Glade",
		"chapter2_title": "Chapter 2: Where Stars Fell",
		"chapter_complete": "Chapter complete!",
		"story": "Story",
		"credits": "Credits",
		"tutorial_skip": "Skip Tutorial",
		"tap_to_continue": "Tap to continue",
		# --- Area names (ids match progression.gd AREA_ORDER) ---
		"area_glade": "Ashen Glade",
		"area_caves": "Whispering Caves",
		"area_frost": "Frostfall Hollow",
		"area_peak": "Ember Peak",
		"area_citadel": "Obsidian Citadel",
		"area_harbor": "Sunken Harbor",
		"area_library": "Ashen Library",
		"area_summit": "Starfall Summit",
		# --- Save transfer & language ---
		"language": "Language",
		"export_save": "Export Save",
		"import_save": "Import Save",
		"save_exported": "Save exported.",
		"save_imported": "Save imported.",
		"import_confirm": "Import this save? Your current progress will be replaced.",
		"import_failed": "Import failed: %s",
		"save_failed": "Save failed.",
		"copy_to_clipboard": "Copy Save to Clipboard",
		"paste_from_clipboard": "Paste Save from Clipboard",
		# --- v7 integration additions ---
		"blocked": "Blocked",
		"sword": "Sword",
		"armor": "Armor",
		"rename": "Rename",
		"companion_locked": "A small Ember Fox waits at the Sunken Harbor. Defeat the harbor boss to welcome it to your party!",
		"story_en_note": "Story text remains in English for now.",
		"your_turn": "Your turn",
		"none_left": "None left",
		"next_foe": "Next foe",

	},
	# ES: machine translation, pending human review.
	"es": {
		# --- Battle buttons ---
		"attack": "Ataque",
		"quick_strike": "Golpe rápido",
		"fireburst": "Ráfaga ígnea",
		"evasive_roll": "Rodada evasiva",
		"defend": "Defender",
		"potion": "Poción",
		"elixir": "Elixir",
		"greater_potion": "Poción mayor",
		"revive_feather": "Pluma de resurrección",
		# --- Screens ---
		"map": "Mapa",
		"shop": "Tienda",
		"hero": "Héroe",
		"quests": "Misiones",
		"modes": "Modos",
		"settings": "Ajustes",
		"achievements": "Logros",
		"crafting": "Fabricación",
		"companion": "Compañero",
		# --- Stats & labels ---
		"gold": "Oro",
		"gems": "Gemas",
		"level": "Nivel",
		"hp": "PV",
		"xp": "EXP",
		"area": "Zona",
		"defense": "Defensa",
		"shards": "Fragmentos",
		"victories": "Victorias",
		"speed": "Velocidad",
		"sound": "Sonido",
		"music": "Música",
		"volume": "Volumen",
		"auto": "Automático",
		"on": "Activado",
		"off": "Desactivado",
		# --- Common actions ---
		"pause": "Pausa",
		"resume": "Reanudar",
		"quit_to_map": "Salir al mapa",
		"back": "Atrás",
		"close": "Cerrar",
		"done": "Hecho",
		"claim": "Reclamar",
		"buy": "Comprar",
		"sell": "Vender",
		"craft": "Fabricar",
		"forge": "Forjar",
		"equip": "Equipar",
		"equipped": "Equipado",
		"upgrade": "Mejorar",
		"play": "Jugar",
		"next": "Siguiente",
		"retry": "Reintentar",
		"cancel": "Cancelar",
		"confirm": "Confirmar",
		"yes": "Sí",
		"no": "No",
		# --- States & results ---
		"locked": "Bloqueado",
		"unlocked": "Desbloqueado",
		"victory": "Victoria",
		"defeat": "Derrota",
		"game_over": "Fin de la partida",
		"ready": "Listo",
		"loading": "Cargando...",
		# --- Battle text ---
		"enemy": "Enemigo",
		"boss": "Jefe",
		"boss_incoming": "JEFE: %s",
		"blocks_the_path": "Un %s bloquea el camino.",
		"turn": "Turno %d",
		"critical": "¡CRÍTICO!",
		"burn": "Quemadura",
		"chill": "Frío",
		"shock": "Descarga",
		"enraged": "Furioso",
		"cooldown": "Recarga: %d",
		"hold_to_preview": "Mantén para previsualizar",
		"will_strike": "Golpeará por unos %d",
		"will_heal": "Curará unos %d",
		"dmg_suffix": "de daño",
		"hp_full": "PV al máximo",
		"level_up": "¡Subiste de nivel! Nivel %d",
		"victory_gold": "+%d de oro",
		"xp_gain": "+%d EXP",
		# --- Modes & scores ---
		"wave": "Oleada",
		"wave_label": "Oleada %d",
		"waves_survived": "Oleadas superadas: %d",
		"score": "Puntuación",
		"score_label": "Puntuación: %d",
		"best": "Récord",
		"best_label": "Récord: %d",
		"new_best": "¡Nuevo récord!",
		"daily_challenge": "Desafío diario",
		"endless": "Infinito",
		"boss_rush": "Asalto de jefes",
		# --- Shop & crafting ---
		"price": "Precio: %d",
		"owned": "Adquirido",
		"materials": "Materiales",
		"reward": "Recompensa",
		"bond": "Vínculo",
		"not_enough_gold": "No tienes suficiente oro.",
		"not_enough_gems": "No tienes suficientes gemas.",
		"unlock_hint": "Derrota al jefe de %s para desbloquear.",
		"achievement_unlocked": "Logro desbloqueado: %s",
		# --- Title & story ---
		"app_title": "Ember Quest",
		"new_game": "Nueva partida",
		"continue_game": "Continuar",
		"welcome_back": "Bienvenido de nuevo, %s",
		"chapter": "Capítulo %d",
		"chapter1_title": "Capítulo 1: Cenizas del claro",
		"chapter2_title": "Capítulo 2: Donde cayeron las estrellas",
		"chapter_complete": "¡Capítulo completado!",
		"story": "Historia",
		"credits": "Créditos",
		"tutorial_skip": "Omitir tutorial",
		"tap_to_continue": "Toca para continuar",
		# --- Area names (ids match progression.gd AREA_ORDER) ---
		"area_glade": "Claro Cenizo",
		"area_caves": "Cuevas Susurrantes",
		"area_frost": "Hondonada Helada",
		"area_peak": "Pico Brasa",
		"area_citadel": "Ciudadela de Obsidiana",
		"area_harbor": "Puerto Hundido",
		"area_library": "Biblioteca Ceniza",
		"area_summit": "Cima de la Estrella Caída",
		# --- Save transfer & language ---
		"language": "Idioma",
		"export_save": "Exportar partida",
		"import_save": "Importar partida",
		"save_exported": "Partida exportada.",
		"save_imported": "Partida importada.",
		"import_confirm": "¿Importar esta partida? Tu progreso actual será reemplazado.",
		"import_failed": "Error al importar: %s",
		"save_failed": "No se pudo guardar.",
		"copy_to_clipboard": "Copiar partida al portapapeles",
		"paste_from_clipboard": "Pegar partida del portapapeles",
		# --- v7 integration additions ---
		"blocked": "Bloqueado",
		"sword": "Espada",
		"armor": "Armadura",
		"rename": "Renombrar",
		"companion_locked": "Un pequeño Zorro de Brasas espera en el Puerto Hundido. ¡Derrota al jefe del puerto para darle la bienvenida a tu grupo!",
		"story_en_note": "El texto de la historia permanece en inglés por ahora.",
		"your_turn": "Tu turno",
		"none_left": "Sin existencias",
		"next_foe": "Siguiente enemigo",

	},
}


## Coerce any stored/OS language value to a supported code.
## Accepts locale forms ("es-MX", "en_US"), full names ("Spanish",
## "Español", "English"), any case; anything else (including null and
## non-strings from a corrupt settings file) falls back to English.
static func normalize_lang(raw: Variant) -> String:
	if not (raw is String):
		return DEFAULT_LANG
	var s := String(raw).strip_edges().to_lower().replace("-", "_")
	if LANGS.has(s):
		return s
	if s.begins_with("es_") or s in ["spanish", "español", "espanol", "castellano"]:
		return "es"
	if s.begins_with("en_") or s == "english":
		return "en"
	return DEFAULT_LANG


## Localized text for `key`. Fallback: lang -> "en" -> the key itself.
static func tr_key(key: String, lang: String = "en") -> String:
	var table: Dictionary = STRINGS.get(normalize_lang(lang), {})
	if table.has(key):
		return String(table[key])
	var source: Dictionary = STRINGS[DEFAULT_LANG]
	if source.has(key):
		return String(source[key])
	return key


## tr_key + "%" formatting. `args` fill the %s/%d specifiers in order.
## With no args (or a template without specifiers) the raw template is
## returned untouched, so a call site can never crash the UI here.
static func trf(key: String, lang: String, args: Array) -> String:
	var template := tr_key(key, lang)
	if args.is_empty() or not template.contains("%"):
		return template
	return template % args


## All source (English) keys, sorted. The key set every lang must cover.
static func keys() -> Array:
	var out: Array = STRINGS[DEFAULT_LANG].keys()
	out.sort()
	return out


## Source keys missing from `lang` (sorted). Must be [] for "es".
static func missing_keys(lang: String) -> Array:
	var table: Dictionary = STRINGS.get(normalize_lang(lang), {})
	var out: Array = []
	for key in STRINGS[DEFAULT_LANG]:
		if not table.has(key):
			out.append(key)
	out.sort()
	return out


## Keys present in `lang` but not in the source (sorted); [] when clean.
## Guards against stale translations of renamed/removed source keys.
static func extra_keys(lang: String) -> Array:
	var table: Dictionary = STRINGS.get(normalize_lang(lang), {})
	var source: Dictionary = STRINGS[DEFAULT_LANG]
	var out: Array = []
	for key in table:
		if not source.has(key):
			out.append(key)
	out.sort()
	return out
