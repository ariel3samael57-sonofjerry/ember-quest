extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const Story := preload("story_v5.gd")
const GL := preload("game_logic.gd")
const Prog := preload("progression.gd")

## Headless tests for Ember Quest v5 story + quests (story_v5.gd):
## intro panels, per-area quest chains (hunt -> collect shards -> boss),
## reward claiming, merchant/boss/victory/defeat dialogue rotation,
## quest log formatting, ending/credits, and state normalization.
## Run:  godot --headless -s res://test_v5_story.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v5_story.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_intro()
	_test_quest_data()
	_test_hunt_and_shards()
	_test_boss_gating()
	_test_rewards()
	_test_dialogue_rotation()
	_test_victory_defeat_variety()
	_test_quest_log()
	_test_ending_credits()
	_test_state_normalization()
	_test_full_playthrough()
	print("TEST_V5_STORY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func check(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", name)


func _is_ascii(text: String) -> bool:
	for i in text.length():
		if text.unicode_at(i) >= 128:
			return false
	return true


func check_eq(actual: Variant, expected: Variant, name: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s — expected %s, got %s" % [name, str(expected), str(actual)])


# ---------------------------------------------------------------------------
func _test_intro() -> void:
	check_eq(Story.INTRO_PANELS.size(), 4, "intro: exactly 4 panels")
	check(Story.INTRO_SKIPPABLE, "intro: skippable flag set")
	for i in Story.INTRO_PANELS.size():
		var panel: Dictionary = Story.INTRO_PANELS[i]
		check(String(panel.get("title", "")) != "", "intro: panel %d has a title" % i)
		check(String(panel.get("body", "")).length() > 40, "intro: panel %d body is substantive" % i)
		check(String(panel.get("icon", "")) != "", "intro: panel %d has an icon hint" % i)
		# Emoji-free: icon hints and text stay in the ASCII range.
		check(_is_ascii(String(panel["icon"])), "intro: panel %d icon is text, not emoji" % i)
		check(_is_ascii(String(panel["body"])), "intro: panel %d body is emoji-free" % i)
	var all_text := ""
	for panel in Story.INTRO_PANELS:
		all_text += String(panel["body"]) + " "
	check(all_text.contains("Ash"), "intro: story names the young knight Ash")
	check(all_text.contains("shard"), "intro: story mentions the scattered shards")
	check(all_text.contains("Obsidian Citadel"), "intro: story names the Obsidian Citadel")

	var state := Story.default_state()
	check(Story.should_show_intro(state), "intro: shown on first run")
	state = Story.mark_intro_seen(state, false)
	check(not Story.should_show_intro(state), "intro: hidden after being seen")
	check(not state["intro_skipped"], "intro: watched-to-end is not a skip")
	state = Story.mark_intro_seen(Story.default_state(), true)
	check(state["intro_skipped"], "intro: skip is recorded")
	check(not Story.should_show_intro(state), "intro: hidden after skip")
	check(Story.should_show_intro({}), "intro: empty state defaults to show")


func _test_quest_data() -> void:
	check_eq(Story.AREA_ORDER, Prog.AREA_ORDER, "quests: area order matches progression.gd")
	for area_id in Story.AREA_ORDER:
		var quests := Story.quests_for_area(String(area_id))
		check_eq(quests.size(), 3, "quests: %s has exactly 3 quests" % area_id)
		check_eq(quests[0]["type"], "hunt", "quests: %s quest 1 is the hunt" % area_id)
		check_eq(quests[1]["type"], "collect_shards", "quests: %s quest 2 is shard collecting" % area_id)
		check_eq(quests[2]["type"], "boss", "quests: %s quest 3 is the boss" % area_id)
		for quest in quests:
			check_eq(quest["area"], area_id, "quests: %s quest area tag" % quest["id"])
			check(int(quest["count"]) >= 1, "quests: %s count >= 1" % quest["id"])
			check(String(quest["title"]) != "", "quests: %s has a title" % quest["id"])
			check(String(quest["flavor"]).length() > 30, "quests: %s has flavor text" % quest["id"])
			var reward: Dictionary = quest["reward"]
			check(int(reward["gold"]) + int(reward["gems"]) + int(reward["potions"]) > 0,
				"quests: %s reward is non-empty" % quest["id"])
		# Hunt targets are real GameLogic enemy families in that area's roster.
		var target := String(quests[0]["target"])
		check(GL.area_roster(Prog.gl_area_id(String(area_id))).has(target),
			"quests: %s hunt target %s is in the area roster" % [area_id, target])
		check_eq(String(GL.family_by_id(target)["id"]), target,
			"quests: %s hunt target is a known family" % area_id)

	# Quest ids are unique across the game; chain index runs 0,1,2.
	var seen := {}
	for area_id in Story.AREA_ORDER:
		var chain := Story.quests_for_area(String(area_id))
		for i in chain.size():
			var qid := String(chain[i]["id"])
			check(not seen.has(qid), "quests: id %s is unique" % qid)
			seen[qid] = true
			check_eq(Story.quest_chain_index(qid), i, "quests: %s chain index %d" % [qid, i])
	check_eq(seen.size(), 24, "quests: 24 quests total (8 areas x 3, v7)")
	check(Story.quest_by_id("nope").is_empty(), "quests: unknown id returns {}")
	check_eq(Story.quests_for_area("ridge").size(), 3, "quests: ridge alias resolves to peak")
	check_eq(Story.area_name("ridge"), "Ember Peak", "quests: ridge alias name")
	check_eq(Story.area_name("frost"), "Frostfall Hollow", "quests: frost display name")
	for area_id in Story.AREA_ORDER:
		check(Story.area_intro(String(area_id)).length() > 30, "quests: %s has an area intro" % area_id)


func _test_hunt_and_shards() -> void:
	var state := Story.default_state()
	# Wrong foe / wrong area: no progress anywhere.
	var res := Story.on_victory(state, "cave_goblin", "glade")
	check_eq(res["progressed"], [], "hunt: goblin in glade does not progress slime hunt")
	res = Story.on_victory(state, "moss_slime", "caves")
	check_eq(res["progressed"], [], "hunt: slime in caves does not progress glade hunt")

	# Hunt progress counts matching victories only; input state untouched.
	var before := Story.default_state()
	res = Story.on_victory(state, "moss_slime", "glade")
	check_eq(res["progressed"], ["glade_hunt"], "hunt: slime victory progresses the hunt")
	check_eq(Story.quest_progress_of(res["state"], "glade_hunt"), 1, "hunt: progress 1/3")
	check_eq(state, before, "hunt: on_victory does not mutate its input state")

	# Shard quest is gated behind the hunt: victories before the hunt is
	# complete drop shards that do NOT count yet (chain rule).
	check_eq(Story.quest_progress_of(res["state"], "glade_shards"), 0,
		"shards: no shard credit while hunt incomplete")
	res = Story.on_victory(res["state"], "moss_slime", "glade")
	res = Story.on_victory(res["state"], "moss_slime", "glade")
	check_eq(res["completed"], ["glade_hunt"], "hunt: completes at 3 slimes")
	check(Story.is_quest_completed(res["state"], "glade_hunt"), "hunt: marked completed")
	check_eq(Story.quest_progress_of(res["state"], "glade_shards"), 0,
		"shards: the completing victory's shard does not retro-count")

	# Now shards count: 1 per victory by default.
	var s: Dictionary = res["state"]
	res = Story.on_victory(s, "ember_wolf", "glade")
	check_eq(res["progressed"], ["glade_shards"], "shards: any foe's victory drops a shard")
	check_eq(Story.quest_progress_of(res["state"], "glade_shards"), 1, "shards: progress 1/3")
	# Multi-shard victory (e.g. Warden 2-shard rule) counts fully, clamped.
	res = Story.on_victory(res["state"], "obsidian_warden", "glade", 5)
	check_eq(res["completed"], ["glade_shards"], "shards: multi-shard gain completes the quest")
	check_eq(Story.quest_progress_of(res["state"], "glade_shards"), 3, "shards: progress clamps at count")

	# Completed quests stop progressing.
	res = Story.on_victory(res["state"], "moss_slime", "glade")
	check_eq(res["progressed"], [], "hunt: completed quests gain no more progress")

	# The generic dispatcher routes events the same way.
	res = Story.quest_progress(Story.default_state(),
		{"type": "victory", "enemy_id": "moss_slime", "area_id": "glade"})
	check_eq(res["progressed"], ["glade_hunt"], "hunt: quest_progress dispatcher works")
	res = Story.quest_progress(Story.default_state(), {"type": "dance_party"})
	check_eq(res["progressed"], [], "hunt: unknown event type is a no-op")


func _complete_area_chain(state: Dictionary, area_id: String) -> Dictionary:
	# Drive an area's hunt + shard quests to completion via real victories.
	var quests := Story.quests_for_area(area_id)
	var target := String(quests[0]["target"])
	var s := state
	for i in int(quests[0]["count"]):
		s = Story.on_victory(s, target, area_id)["state"]
	for i in int(quests[1]["count"]):
		s = Story.on_victory(s, target, area_id)["state"]
	return s


func _test_boss_gating() -> void:
	# Boss defeated before the chain is ready: boss quest does NOT complete,
	# and its shards do not count toward the still-locked collect quest.
	var state := Story.default_state()
	check(not Story.is_quest_unlocked(state, "glade_boss"), "boss gate: boss quest starts locked")
	check(not Story.is_quest_unlocked(state, "glade_shards"), "boss gate: shard quest starts locked")
	check(Story.is_quest_unlocked(state, "glade_hunt"), "boss gate: hunt starts unlocked")
	var res := Story.on_boss_defeat(state, "glade")
	check_eq(res["completed"], [], "boss gate: early boss defeat completes nothing")
	check(not Story.is_quest_completed(res["state"], "glade_boss"), "boss gate: boss quest uncompleted")
	check_eq(Story.quest_progress_of(res["state"], "glade_shards"), 0,
		"boss gate: early boss shards do not count")

	# Hunt done but shards incomplete: still gated.
	state = Story.default_state()
	for i in 3:
		state = Story.on_victory(state, "moss_slime", "glade")["state"]
	check(Story.is_quest_unlocked(state, "glade_shards"), "boss gate: shard quest unlocks after hunt")
	check(not Story.is_quest_unlocked(state, "glade_boss"), "boss gate: boss still locked mid-chain")
	res = Story.on_boss_defeat(state, "glade")
	check(not Story.is_quest_completed(res["state"], "glade_boss"),
		"boss gate: boss defeat before shards done does not complete boss quest")
	check_eq(Story.quest_progress_of(res["state"], "glade_shards"), Story.BOSS_SHARD_DROP,
		"boss gate: boss drops shards toward the unlocked collect quest")

	# Full chain: boss quest unlocks and a boss defeat completes it.
	state = _complete_area_chain(Story.default_state(), "glade")
	check(Story.is_quest_unlocked(state, "glade_boss"), "boss gate: boss unlocks after hunt + shards")
	res = Story.on_boss_defeat(state, "glade")
	check_eq(res["completed"], ["glade_boss"], "boss gate: boss defeat completes the boss quest")
	check(Story.is_quest_completed(res["state"], "glade_boss"), "boss gate: boss quest completed")

	# A boss victory routed through on_victory(is_boss) works identically,
	# and a normal victory never completes the boss quest.
	state = _complete_area_chain(Story.default_state(), "caves")
	res = Story.on_victory(state, "stone_golem", "caves")
	check(not Story.is_quest_completed(res["state"], "caves_boss"),
		"boss gate: normal victory does not complete boss quest")
	res = Story.on_victory(state, "boss_frost", "caves", 3, true)
	check(Story.is_quest_completed(res["state"], "caves_boss"),
		"boss gate: on_victory(is_boss) completes boss quest")
	# Boss defeat in another area does not leak progress.
	res = Story.on_boss_defeat(state, "glade")
	check(not Story.is_quest_completed(res["state"], "caves_boss"),
		"boss gate: glade boss does not complete caves boss quest")


func _test_rewards() -> void:
	var state := _complete_area_chain(Story.default_state(), "glade")
	# Claim before completion fails and changes nothing.
	var res := Story.claim_reward(state, "glade_boss")
	check(not res["ok"], "reward: claim before completion fails")
	check_eq(res["reward"], {"gold": 0, "gems": 0, "potions": 0}, "reward: failed claim pays nothing")
	check_eq(res["state"], Story.normalize_state(state), "reward: failed claim leaves state unchanged")

	# Claim a completed quest: exact reward, marked claimed.
	res = Story.claim_reward(state, "glade_hunt")
	check(res["ok"], "reward: claim after completion ok")
	check_eq(res["reward"], {"gold": 30, "gems": 0, "potions": 1}, "reward: glade hunt pays 30g + 1 potion")
	check(Story.is_quest_claimed(res["state"], "glade_hunt"), "reward: claimed flag set")
	# Second claim pays nothing (once-only).
	var again := Story.claim_reward(res["state"], "glade_hunt")
	check(not again["ok"], "reward: second claim fails (once-only)")
	check_eq(again["reward"], {"gold": 0, "gems": 0, "potions": 0}, "reward: second claim pays nothing")
	# Unknown quest fails cleanly.
	check(not Story.claim_reward(state, "nope")["ok"], "reward: unknown quest claim fails")

	# claimable_quests + claim_all_rewards sum correctly.
	state = Story.on_boss_defeat(state, "glade")["state"]
	check_eq(Story.claimable_quests(state), ["glade_hunt", "glade_shards", "glade_boss"],
		"reward: all 3 glade quests claimable")
	var all := Story.claim_all_rewards(state)
	check_eq(all["claimed"], ["glade_hunt", "glade_shards", "glade_boss"], "reward: claim-all claims all")
	check_eq(all["reward"], {"gold": 145, "gems": 5, "potions": 2}, "reward: claim-all sums rewards")
	check_eq(Story.claimable_quests(all["state"]), [], "reward: nothing left claimable")
	var all2 := Story.claim_all_rewards(all["state"])
	check_eq(all2["claimed"], [], "reward: claim-all twice pays nothing more")
	check_eq(all2["reward"], {"gold": 0, "gems": 0, "potions": 0}, "reward: claim-all twice sums zero")

	# Applying a reward to a hero dict lands on the right fields.
	var hero := GL.make_hero()
	Story.apply_reward_to_hero(hero, all["reward"], 3)
	check_eq(hero["gold"], 145, "reward: hero gold applied")
	check_eq(hero["gems"], 15, "reward: hero gems applied (10 + 5)")
	check_eq(hero["potions"], 4, "reward: hero potions applied (2 + 2)")
	check_eq(hero["quests_completed"], 3, "reward: hero quests_completed bumped")


func _test_dialogue_rotation() -> void:
	# Merchant: 5+ lines per area (spec), 6 shipped; generic fallback exists.
	for area_id in Story.AREA_ORDER:
		var pool := Story.merchant_lines_for(String(area_id))
		check(pool.size() >= 5, "merchant: %s has 5+ lines" % area_id)
		for line in pool:
			check(String(line).length() > 20, "merchant: %s line is substantive" % area_id)
	check(Story.merchant_lines_for("nowhere").size() >= 5, "merchant: generic fallback pool exists")
	check_eq(Story.merchant_line("nowhere", 0), Story.merchant_lines_for("generic")[0],
		"merchant: unknown area falls back to generic")
	check_eq(Story.merchant_line("ridge", 3), Story.merchant_line("peak", 3),
		"merchant: ridge alias matches peak")

	# Rotation: consecutive seeds never repeat; a full cycle covers the pool.
	for area_id in Story.AREA_ORDER:
		var pool := Story.merchant_lines_for(String(area_id))
		var seen := {}
		var prev := ""
		var repeats := 0
		for seed in 60:
			var line := Story.merchant_line(String(area_id), seed)
			if line == prev:
				repeats += 1
			prev = line
			seen[line] = true
		check_eq(repeats, 0, "merchant: %s never repeats back-to-back" % area_id)
		check_eq(seen.size(), pool.size(), "merchant: %s rotation covers every line" % area_id)
	# Deterministic: same seed, same line.
	check_eq(Story.merchant_line("glade", 7), Story.merchant_line("glade", 7),
		"merchant: picker is deterministic")

	# Shop-visit counter drives the rotation.
	var state := Story.default_state()
	var lines: Array = []
	for i in 6:
		state = Story.note_shop_visit(state)
		lines.append(Story.merchant_line("caves", int(state["shop_visits"])))
	check_eq(lines.size(), 6, "merchant: 6 visits produce 6 greetings")
	for i in range(1, lines.size()):
		check(lines[i] != lines[i - 1], "merchant: visit %d greeting differs from previous" % i)

	# Boss taunts: exactly 3 per boss kind, kinds match GameLogic's rotation.
	for kind in ["boss_guardian", "boss_frost", "boss_storm"]:
		var pool := Story.boss_taunts_for(kind)
		check_eq(pool.size(), 3, "taunts: %s has 3 taunts" % kind)
		for line in pool:
			check(String(line).length() > 20, "taunts: %s taunt is substantive" % kind)
		var prev := ""
		var repeats := 0
		for seed in 30:
			var line := Story.boss_taunt(kind, seed)
			if line == prev:
				repeats += 1
			prev = line
		check_eq(repeats, 0, "taunts: %s never repeats back-to-back" % kind)
	for n in 9:
		check_eq(Story.boss_kind_id(n), GL.boss_kind_id(n),
			"taunts: boss kind rotation matches GameLogic at %d" % n)
	check_eq(Story.boss_taunt("boss_unknown", 0), Story.boss_taunt("boss_guardian", 0),
		"taunts: unknown boss kind falls back to guardian")


func _test_victory_defeat_variety() -> void:
	check(Story.VICTORY_LINES.size() >= 6, "victory: 6+ victory lines")
	check(Story.DEFEAT_LINES.size() >= 6, "defeat: 6+ defeat lines")
	var seen_v := {}
	var seen_d := {}
	var prev_v := ""
	var prev_d := ""
	var repeats := 0
	for battle in 80:
		var v := Story.victory_line(battle)
		var d := Story.defeat_line(battle)
		if v == prev_v or d == prev_d:
			repeats += 1
		prev_v = v
		prev_d = d
		seen_v[v] = true
		seen_d[d] = true
	check_eq(repeats, 0, "variety: no immediate repeats over 80 battles")
	check_eq(seen_v.size(), Story.VICTORY_LINES.size(), "variety: every victory line appears")
	check_eq(seen_d.size(), Story.DEFEAT_LINES.size(), "variety: every defeat line appears")
	# First cycle alone covers the whole pool (stride is coprime to pool size).
	var first_cycle := {}
	for battle in Story.VICTORY_LINES.size():
		first_cycle[Story.victory_line(battle)] = true
	check_eq(first_cycle.size(), Story.VICTORY_LINES.size(), "variety: first cycle covers all victory lines")
	check_eq(Story.victory_line(3), Story.victory_line(3), "variety: picker is deterministic")
	# Battle counter integration.
	var state := Story.note_battle(Story.default_state())
	check_eq(state["battles"], 1, "variety: note_battle increments the counter")


func _test_quest_log() -> void:
	var lines := Story.quest_log_lines(Story.default_state())
	check(not lines.is_empty(), "log: quest log is non-empty")
	# 5 area headers + 15 quest rows.
	check_eq(lines.size(), 32, "log: 8 headers + 24 quest rows (v7)")
	for area_id in Story.AREA_ORDER:
		check(lines.has(Story.area_name(String(area_id))), "log: header for %s" % area_id)
	var joined := "\n".join(lines)
	check(joined.contains("Slime Round-Up"), "log: hunt quest listed by title")
	check(joined.contains("locked"), "log: locked quests are marked locked")
	check(joined.contains("(0/3)"), "log: fresh hunt shows 0/3 progress")
	check(not joined.contains("✓"), "log: no check marks before any completion")

	# Mid-progress, complete-unclaimed, and claimed rows render distinctly.
	var state: Dictionary = Story.on_victory(Story.default_state(), "moss_slime", "glade")["state"]
	joined = "\n".join(Story.quest_log_lines(state))
	check(joined.contains("(1/3)"), "log: progress row shows 1/3")
	state = _complete_area_chain(state, "glade")
	joined = "\n".join(Story.quest_log_lines(state))
	check(joined.contains("★"), "log: complete-unclaimed quests starred")
	check(joined.contains("Claim: 30 gold"), "log: claim row names the reward")
	state = Story.claim_reward(state, "glade_hunt")["state"]
	joined = "\n".join(Story.quest_log_lines(state))
	check(joined.contains("✓ Slime Round-Up"), "log: claimed quest shows a check mark")
	# Per-area log returns just that area's rows.
	check_eq(Story.quest_log_lines_for_area(state, "caves").size(), 3, "log: per-area log has 3 rows")
	check_eq(Story.quest_log_lines_for_area(state, "ridge").size(), 3, "log: ridge alias per-area log")


func _test_ending_credits() -> void:
	check(Story.ENDING_PANELS.size() >= 3, "ending: 3+ ending panels")
	for i in Story.ENDING_PANELS.size():
		var panel: Dictionary = Story.ENDING_PANELS[i]
		check(String(panel.get("title", "")) != "", "ending: panel %d titled" % i)
		check(String(panel.get("body", "")).length() > 40, "ending: panel %d substantive" % i)
	check(Story.ENDING_TEXT.length() > 100, "ending: ending text is substantive")
	check(Story.ENDING_TEXT.contains("Ember Heart"), "ending: ending text resolves the Heart")

	var credits := "\n".join(Story.CREDITS_LINES)
	check(credits.contains("EMBER QUEST"), "credits: game title present")
	check(credits.contains("Made with Godot"), "credits: 'Made with Godot' present")
	check(credits.contains("CC0"), "credits: CC0 license named")
	check(credits.contains("KayKit"), "credits: KayKit pack credited")
	check(credits.contains("Quaternius"), "credits: Quaternius credited")
	check(credits.contains("Kenney"), "credits: Kenney credited")
	check(credits.contains("ASSETS.md"), "credits: full attributions point at ASSETS.md")

	# Finale gating: ending only after the Citadel boss quest completes.
	var state := Story.default_state()
	check(not Story.is_finale_complete(state), "ending: finale incomplete at start")
	for area_id in Story.AREA_ORDER:
		state = _complete_area_chain(state, String(area_id))
		state = Story.on_boss_defeat(state, String(area_id))["state"]
	check(Story.is_finale_complete(state), "ending: finale completes after Citadel boss quest")
	check_eq(Story.completed_quest_count(state), 24, "ending: all 24 quests complete (v7)")
	state = Story.mark_ending_seen(state)
	check(state["ending_seen"], "ending: ending_seen recorded")


func _test_state_normalization() -> void:
	# JSON round-trip (floats) normalizes back to the same state.
	var state := _complete_area_chain(Story.default_state(), "glade")
	state = Story.claim_reward(state, "glade_hunt")["state"]
	state = Story.mark_intro_seen(state, true)
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	var restored := Story.normalize_state(parsed)
	check_eq(restored, Story.normalize_state(state), "state: JSON round-trip is lossless")
	check(restored["quests"]["glade_hunt"]["progress"] is int, "state: JSON floats coerced to int")

	# Corrupt / partial saves clean up safely.
	var cleaned := Story.normalize_state({
		"intro_seen": true,
		"quests": {
			"glade_hunt": {"progress": 99, "completed": false, "claimed": true},
			"bogus_quest": {"progress": 5, "completed": true, "claimed": true},
			"caves_hunt": {"progress": -3, "completed": false, "claimed": true},
		},
		"battles": -2,
	})
	check_eq(Story.quest_progress_of(cleaned, "glade_hunt"), 3, "state: over-progress clamps to count")
	check(Story.is_quest_completed(cleaned, "glade_hunt"), "state: clamped progress implies completed")
	check(Story.is_quest_claimed(cleaned, "glade_hunt"), "state: claimed survives when completed")
	check_eq(Story.quest_progress_of(cleaned, "caves_hunt"), 0, "state: negative progress clamps to 0")
	check(not Story.is_quest_claimed(cleaned, "caves_hunt"), "state: claimed without completion is dropped")
	check_eq(cleaned["battles"], 0, "state: negative battle count clamps to 0")
	check_eq(cleaned["quests"].size(), 24, "state: unknown quest ids dropped, all 24 present (v7)")
	check_eq(Story.normalize_state(null), Story.default_state(), "state: null state -> defaults")
	check_eq(Story.normalize_state("junk"), Story.default_state(), "state: non-dict state -> defaults")


func _test_full_playthrough() -> void:
	# End-to-end: play every area's chain in order, claim everything, and
	# confirm the totals and the finale trigger.
	var state := Story.default_state()
	var hero := GL.make_hero()
	var gold_start: int = hero["gold"]
	for area_id in Story.AREA_ORDER:
		state = _complete_area_chain(state, String(area_id))
		state = Story.on_boss_defeat(state, String(area_id))["state"]
		var res := Story.claim_all_rewards(state)
		state = res["state"]
		Story.apply_reward_to_hero(hero, res["reward"], res["claimed"].size())
	check_eq(Story.completed_quest_count(state), 24, "playthrough: all 24 quests completed (v7)")
	check_eq(Story.claimable_quests(state), [], "playthrough: every reward claimed")
	check(Story.is_finale_complete(state), "playthrough: finale trigger fires")
	# Reward totals across the whole game (sum of AREA_QUESTS rewards).
	var total_gold := 0
	var total_gems := 0
	var total_potions := 0
	for area_id in Story.AREA_ORDER:
		for quest in Story.quests_for_area(String(area_id)):
			total_gold += int(quest["reward"]["gold"])
			total_gems += int(quest["reward"]["gems"])
			total_potions += int(quest["reward"]["potions"])
	check_eq(hero["gold"] - gold_start, total_gold, "playthrough: hero gold matches quest rewards")
	check_eq(hero["gems"], 10 + total_gems, "playthrough: hero gems match quest rewards")
	check_eq(hero["potions"], 2 + total_potions, "playthrough: hero potions match quest rewards")
	check_eq(hero["quests_completed"], 24, "playthrough: hero quests_completed is 24 (v7)")
	# Final quest log: every row checked.
	var joined := "\n".join(Story.quest_log_lines(state))
	check_eq(joined.count("✓"), 24, "playthrough: quest log shows 24 check marks (v7)")
