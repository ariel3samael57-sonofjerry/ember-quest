class_name BattleFx
extends RefCounted
## Ember Quest v4 — victory/defeat polish helpers (Worker C).
##
## Coordinator API:
##   BattleFx.count_up_label(gold_label, old_gold, new_gold, 0.8, "● Gold ")
##   BattleFx.fade_transition(victory_panel, true, 0.35)    # fade in
##   BattleFx.fade_transition(victory_panel, false, 0.3)    # fade out + hide
##
## Both return the Tween they created (or null if the control is not inside
## the tree yet), so the coordinator can await `tween.finished`. Starting a
## new helper on the same control kills the previous helper's tween, so
## rapid re-triggers never fight. Fades are smooth alpha ramps (no strobing),
## so they are safe under Accessibility.reduce_flash; pass instant=true to
## snap instead of animating.

const _META_COUNT_TWEEN := "battlefx_count_tween"
const _META_FADE_TWEEN := "battlefx_fade_tween"


## Counts a Label's number from `from` to `to` over `duration` seconds with
## an ease-out curve (rewards tally: gold, gems, XP). Text is written as
## prefix + number + suffix each step; thousands are comma-separated.
static func count_up_label(label: Label, from: int, to: int, duration: float = 0.8, prefix: String = "", suffix: String = "") -> Tween:
	if label == null:
		return null
	_kill_meta_tween(label, _META_COUNT_TWEEN)
	if not label.is_inside_tree() or duration <= 0.0 or from == to:
		label.text = prefix + _format_int(to) + suffix
		return null
	var tw := label.create_tween()
	label.set_meta(_META_COUNT_TWEEN, tw)
	var set_value := func(v: float) -> void:
		label.text = prefix + _format_int(int(round(v))) + suffix
	set_value.call(float(from))
	tw.tween_method(set_value, float(from), float(to), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw


## Fades a Control in (visible=true, alpha 0->1) or out (alpha ->0, then
## visible=false). Uses modulate alpha only — layout and input state are
## untouched except visibility at the ends. instant=true snaps.
static func fade_transition(control: Control, fade_in: bool, duration: float = 0.35, instant: bool = false) -> Tween:
	if control == null:
		return null
	_kill_meta_tween(control, _META_FADE_TWEEN)
	if instant or duration <= 0.0 or not control.is_inside_tree():
		control.modulate.a = 1.0 if fade_in else 0.0
		control.visible = fade_in
		return null
	var tw := control.create_tween()
	control.set_meta(_META_FADE_TWEEN, tw)
	if fade_in:
		control.visible = true
		control.modulate.a = 0.0
		tw.tween_property(control, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(control, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: control.visible = false)
	return tw


static func _kill_meta_tween(node: Node, meta: String) -> void:
	if node.has_meta(meta):
		var old: Variant = node.get_meta(meta)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		node.remove_meta(meta)


static func _format_int(v: int) -> String:
	var neg := v < 0
	var digits := str(absi(v))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if neg else "") + digits + out
