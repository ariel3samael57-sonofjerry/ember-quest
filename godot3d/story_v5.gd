extends RefCounted
class_name StoryV5

## Ember Quest v5 — STORY + QUESTS (pure data + pure helpers, no scenes/UI).
## Companion to game_logic.gd (battle), progression.gd (unlocks/shop/save v4)
## and areas_v4.gd (stages). This file adds the narrative layer: intro panels,
## a 3-quest chain per area (hunt -> collect ember shards -> defeat the boss),
## merchant dialogue, boss taunts, victory/defeat lines, the ending, and
## credits. It never touches the scene tree, GameLogic, or Progression; the
## coordinator (battle.gd) owns a story state Dictionary and calls these
## helpers at the hooks listed below.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## State (JSON-safe; nest it under a "story" key in the save file):
##   var story: Dictionary = StoryV5.default_state()
##   story = StoryV5.normalize_state(loaded.get("story", {}))  # on load
##   # state shape:
##   #   {version: 5, intro_seen: bool, intro_skipped: bool,
##   #    ending_seen: bool, battles: int, shop_visits: int,
##   #    quests: {quest_id: {progress: int, completed: bool, claimed: bool}}}
##
## Title / first run:
##   if StoryV5.should_show_intro(story):  # show INTRO_PANELS, skippable
##       story = StoryV5.mark_intro_seen(story, skipped)
##
## Battle victory (battle.gd victory tally, after prog.on_boss_victory):
##   var res := StoryV5.on_victory(story, logic.current_enemy_id(),
##       _prog_id(logic.current_area), shard_gain)
##   story = res["state"]
##   for qid in res["completed"]:  # newly completed quest ids, in chain order
##       var claim := StoryV5.claim_reward(story, qid)
##       story = claim["state"]
##       if claim["ok"]: StoryV5.apply_reward_to_hero(logic.hero, claim["reward"])
##   # res["progressed"] lists quests whose progress rose (for a toast).
##   # shard_gain: ember shards this victory dropped. Default 1 per victory;
##   # pass the victory event's "shards" value when it is larger.
##
## Boss victory (in addition to / instead of on_victory for the boss foe):
##   var res := StoryV5.on_boss_defeat(story, area_id)   # boss quest + shards
##   if StoryV5.is_finale_complete(story) and not story["ending_seen"]:
##       # show ENDING_PANELS / ENDING_TEXT, then CREDITS_LINES
##       story = StoryV5.mark_ending_seen(story)
##
## Boss intro (battle.gd _boss_intro): pick a taunt for the boss kind:
##   var kind := StoryV5.boss_kind_id(logic.bosses_defeated)  # pre-victory count
##   label.text = StoryV5.boss_taunt(kind, logic.bosses_defeated)
##
## Shop open (shop_screen show_message / greeting label):
##   story = StoryV5.note_shop_visit(story)
##   shop.show_message(StoryV5.merchant_line(area_id, int(story["shop_visits"])))
##
## Victory / defeat tally flavour:
##   StoryV5.victory_line(int(story["battles"]))  # note_battle() increments
##   StoryV5.defeat_line(int(story["battles"]))
##
## Quest log screen (map/hero screen): one String per row, grouped by area:
##   for line in StoryV5.quest_log_lines(story): add_label(line)
##
## QUEST CHAIN RULES (mirrors GameLogic's pre-victory prerequisite rule):
## each area's chain is hunt -> collect -> boss. A quest only gains progress
## when every earlier quest in its chain was ALREADY complete before the
## event, so a boss defeated early does not finish the boss quest — the
## quest log shows it as locked until the hunt and shard quests are done,
## and the boss can simply be challenged again. Rewards claim exactly once
## (claim_reward fails on a second claim). All helpers are pure: they
## return a NEW state Dictionary and never mutate their input.

const STATE_VERSION := 5

## Ember shards a normal victory drops for the collect quest. The boss
## victory drops BOSS_SHARD_DROP. The coordinator may override per victory
## by passing shard_gain to on_victory().
const SHARDS_PER_VICTORY := 1
const BOSS_SHARD_DROP := 3

# Area ids follow progression.gd AREA_ORDER ("peak", alias "ridge").
const AREA_ORDER := ["glade", "caves", "frost", "peak", "citadel", "harbor", "library", "summit"] # v7: + Chapter 2
const AREA_ALIASES := {"ridge": "peak"}
const AREA_NAMES := {
	"glade": "Ashen Glade",
	"caves": "Whispering Caves",
	"frost": "Frostfall Hollow",
	"peak": "Ember Peak",
	"citadel": "Obsidian Citadel",
	"harbor": "Sunken Harbor",
	"library": "Ashen Library",
	"summit": "Starfall Summit",
}

# ---------------------------------------------------------------------------
# Intro — 4 panels. "icon" is a text hint for the coordinator's medallion
# (single letter / word), never an emoji.
# ---------------------------------------------------------------------------
const INTRO_SKIPPABLE := true
const INTRO_PANELS := [
	{
		"title": "The Ember Heart",
		"body": "Long ago, the Ember Heart kept every land warm and bright. Its light helped seeds sprout in the Ashen Glade, crystals glow in the Whispering Caves, and snow sparkle in Frostfall Hollow.",
		"icon": "flame",
	},
	{
		"title": "The Shattering",
		"body": "One stormy night the Ember Heart broke into glowing shards and scattered across five lands. Without its light, the paths grew dark, and the grumpy creatures of the wilds began to block every road.",
		"icon": "shard",
	},
	{
		"title": "A Young Knight",
		"body": "Ash, a young knight with a brave heart and a trusty blade, picked up a lantern and made a promise: gather every ember shard, help every land, and bring the light back home.",
		"icon": "sword",
	},
	{
		"title": "The Road Ahead",
		"body": "From the Ashen Glade to the Obsidian Citadel, each land holds shards, and a mighty boss guarding the way onward. Win battles, finish quests, and relight the Ember Heart. Your quest begins now!",
		"icon": "map",
	},
]

# Two-line flavour shown when entering an area (map preview / travel toast).
const AREA_INTROS := {
	"glade": "Sunbeams drift through quiet pines. Bouncy Moss Slimes have forgotten their manners — a friendly bonk should remind them.",
	"caves": "Crystals hum softly in the dark. Cave Goblin scouts guard the seams, and something stony rumbles deeper in.",
	"frost": "Auroras ripple over endless snow. Frost Wolves prowl the drifts, and the ice itself seems to be watching.",
	"peak": "Ash drifts like grey snow over glowing lava. Ash Hounds and Magma Imps make every step a warm one.",
	"citadel": "Broken obsidian towers lean over a violet rune ring. The Citadel's elite Wardens guard the last shards of all.",
	"harbor": "Half-sunken docks glow with sea-glass lanterns. Tide Crabs click along the planks, and something small and brave is hiding near the boats.",
	"library": "Burned shelves lean like dominoes in amber light. Page Wraiths drift between the stacks, reading over your shoulder.",
	"summit": "Fallen stars cool in craters of dark glass. Star Wolves pad through silver dust under a sky full of light.",
}

# ---------------------------------------------------------------------------
# Quests — exactly 3 per area: hunt, collect_shards, boss (chain order).
# Fields: id, area, type ("hunt" | "collect_shards" | "boss"), target
# (enemy family id for hunt; "ember_shard" for collect; boss kind slot
# "area_boss" for boss), count, reward {gold, gems, potions}, title, flavor.
# ---------------------------------------------------------------------------
const AREA_QUESTS := {
	"glade": [
		{"id": "glade_hunt", "area": "glade", "type": "hunt", "target": "moss_slime", "count": 3,
			"reward": {"gold": 30, "gems": 0, "potions": 1},
			"title": "Slime Round-Up",
			"flavor": "The Moss Slimes are bouncing all over the garden paths. Gently bonk 3 of them back to the pond."},
		{"id": "glade_shards", "area": "glade", "type": "collect_shards", "target": "ember_shard", "count": 3,
			"reward": {"gold": 40, "gems": 2, "potions": 0},
			"title": "First Sparks",
			"flavor": "Ember shards glimmer after every victory. Gather 3 from the Glade to warm your lantern."},
		{"id": "glade_boss", "area": "glade", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 75, "gems": 3, "potions": 1},
			"title": "Guardian of the Glade",
			"flavor": "A mighty boss blocks the forest gate. Defeat it to open the road to the Whispering Caves."},
	],
	"caves": [
		{"id": "caves_hunt", "area": "caves", "type": "hunt", "target": "cave_goblin", "count": 4,
			"reward": {"gold": 60, "gems": 0, "potions": 1},
			"title": "Scout Trouble",
			"flavor": "Cave Goblin scouts keep moving the trail markers. Outsmart 4 of them so travellers can find their way."},
		{"id": "caves_shards", "area": "caves", "type": "collect_shards", "target": "ember_shard", "count": 4,
			"reward": {"gold": 80, "gems": 3, "potions": 0},
			"title": "Crystal Sparks",
			"flavor": "Shards hide among the crystal seams. Collect 4 from victories in the caves."},
		{"id": "caves_boss", "area": "caves", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 110, "gems": 4, "potions": 1},
			"title": "Heart of the Mountain",
			"flavor": "The caves' boss rumbles in the deepest chamber. Defeat it to climb toward Frostfall Hollow."},
	],
	"frost": [
		{"id": "frost_hunt", "area": "frost", "type": "hunt", "target": "frost_wolf", "count": 4,
			"reward": {"gold": 90, "gems": 0, "potions": 1},
			"title": "Paws in the Snow",
			"flavor": "Frost Wolves chase every sled that crosses the hollow. Send 4 of them padding home."},
		{"id": "frost_shards", "area": "frost", "type": "collect_shards", "target": "ember_shard", "count": 5,
			"reward": {"gold": 120, "gems": 4, "potions": 0},
			"title": "Warmth in Winter",
			"flavor": "Each shard melts a little circle of snow. Gather 5 so the hollow's lanterns can glow again."},
		{"id": "frost_boss", "area": "frost", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 150, "gems": 5, "potions": 1},
			"title": "The Frozen Throne",
			"flavor": "A colossal boss rules the ice fields. Defeat it to reach the slopes of Ember Peak."},
	],
	"peak": [
		{"id": "peak_hunt", "area": "peak", "type": "hunt", "target": "ash_hound", "count": 5,
			"reward": {"gold": 130, "gems": 0, "potions": 1},
			"title": "Hounds of Ash",
			"flavor": "Ash Hounds nip at every boot on the mountain path. Best 5 of them to make the trail safe."},
		{"id": "peak_shards", "area": "peak", "type": "collect_shards", "target": "ember_shard", "count": 5,
			"reward": {"gold": 160, "gems": 5, "potions": 0},
			"title": "Sparks of the Summit",
			"flavor": "The peak's shards burn the brightest of all. Collect 5 from your victories on the mountain."},
		{"id": "peak_boss", "area": "peak", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 190, "gems": 6, "potions": 2},
			"title": "Lord of the Caldera",
			"flavor": "The peak's boss circles the crater, wings stirring the ash. Defeat it to descend to the Obsidian Citadel."},
	],
	"citadel": [
		{"id": "citadel_hunt", "area": "citadel", "type": "hunt", "target": "citadel_sentinel", "count": 5,
			"reward": {"gold": 180, "gems": 0, "potions": 2},
			"title": "Sentinels at the Gate",
			"flavor": "Citadel Sentinels patrol the shattered walls. Slip past 5 of them to reach the rune ring."},
		{"id": "citadel_shards", "area": "citadel", "type": "collect_shards", "target": "ember_shard", "count": 6,
			"reward": {"gold": 220, "gems": 7, "potions": 0},
			"title": "The Last Shards",
			"flavor": "Only a handful of shards remain, guarded by the Citadel's finest. Gather the final 6."},
		{"id": "citadel_boss", "area": "citadel", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 300, "gems": 10, "potions": 2},
			"title": "Relight the Ember Heart",
			"flavor": "The Citadel's boss holds the heart's core. Defeat it, and the five lands will glow once more."},
	],
	"harbor": [
		{"id": "harbor_hunt", "area": "harbor", "type": "hunt", "target": "tide_crab", "count": 4,
			"reward": {"gold": 260, "gems": 0, "potions": 2},
			"title": "Crabby Docks",
			"flavor": "Tide Crabs have claimed the harbor planks and pinch every boot. Best 4 of them to reopen the docks."},
		{"id": "harbor_shards", "area": "harbor", "type": "collect_shards", "target": "ember_shard", "count": 6,
			"reward": {"gold": 300, "gems": 8, "potions": 0},
			"title": "Lanterns of the Deep",
			"flavor": "Shards washed up with the tide glimmer between the boats. Gather 6 — and keep an eye out for a small fox with ember-bright fur."},
		{"id": "harbor_boss", "area": "harbor", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 400, "gems": 10, "potions": 2},
			"title": "The Tide Leviathan",
			"flavor": "The harbor's boss rises from the deep, and the little Ember Fox is counting on you. Defeat it — a loyal friend will join your road."},
	],
	"library": [
		{"id": "library_hunt", "area": "library", "type": "hunt", "target": "page_wraith", "count": 5,
			"reward": {"gold": 340, "gems": 0, "potions": 2},
			"title": "Shhh!",
			"flavor": "Page Wraiths rustle and whisper through the stacks. Quiet 5 of them so the library can rest."},
		{"id": "library_shards", "area": "library", "type": "collect_shards", "target": "ember_shard", "count": 7,
			"reward": {"gold": 380, "gems": 9, "potions": 0},
			"title": "Sparks Between Pages",
			"flavor": "Shards glow like bookmarks in the burned halls. Collect 7 from your victories among the shelves."},
		{"id": "library_boss", "area": "library", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 480, "gems": 12, "potions": 2},
			"title": "The Last Librarian",
			"flavor": "The library's boss guards the final shelf of the Shattered Crown's tale. Defeat it to climb toward Starfall Summit."},
	],
	"summit": [
		{"id": "summit_hunt", "area": "summit", "type": "hunt", "target": "star_wolf", "count": 5,
			"reward": {"gold": 420, "gems": 0, "potions": 2},
			"title": "Wolves of Silver Dust",
			"flavor": "Star Wolves circle the craters, eyes bright as comets. Best 5 of them to clear the summit path."},
		{"id": "summit_shards", "area": "summit", "type": "collect_shards", "target": "ember_shard", "count": 8,
			"reward": {"gold": 460, "gems": 10, "potions": 0},
			"title": "Gathering Starlight",
			"flavor": "The last shards fell with the stars themselves. Gather the final 8 to mend the Shattered Crown."},
		{"id": "summit_boss", "area": "summit", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 600, "gems": 15, "potions": 3},
			"title": "Mend the Shattered Crown",
			"flavor": "The summit's boss holds the crown's last piece above the clouds. Defeat it, and the eight lands will shine as one."},
	],
}

# ---------------------------------------------------------------------------
# Merchant dialogue — 6 rotating lines per area + 6 generic fallbacks.
# Pick with merchant_line(area_id, seed); seed with the shop-visit counter
# (note_shop_visit) so consecutive visits rotate without immediate repeats.
# ---------------------------------------------------------------------------
const MERCHANT_LINES := {
	"glade": [
		"Welcome to the Glade, young knight! The slimes keep stealing my signposts, but the potions are safe with me.",
		"Mind the moss — it tickles. Now, what can I get you?",
		"Gathering ember shards? Splendid! A warm lantern makes a brave heart.",
		"Fresh potions, brewed at dawn. The pond slimes approve — from a distance.",
		"You have the look of a hero about you. Heroes get my best prices. Everyone gets my best prices.",
		"That boss at the forest gate snores like thunder. A potion or two never hurts before a big rumble.",
	],
	"caves": [
		"Ah, a customer! The goblins keep rearranging my shelves, so everything is a surprise today.",
		"Crystal light makes gems sparkle, doesn't it? I accept them gladly.",
		"Watch your step — the golems leave pebbles everywhere. Pebbles are free, by the way.",
		"Deep-cave special: potions that glow in the dark. Same potion, extra confidence.",
		"The mountain hums when a hero passes. It has been humming a lot lately.",
		"If you hear whispering, it is only the crystals. They gossip about the boss downstairs.",
	],
	"frost": [
		"Brrr — come in, come in! The stove is on and the potions are only slightly frozen.",
		"Frost Wolves stole my mittens again. Trade you a potion for a good story?",
		"Aurora nights are fine for business. Everyone wants something warm to hold.",
		"Your lantern burns brighter every visit. The hollow notices these things.",
		"El... I mean, elixirs! Nothing warms a knight like an elixir. Except soup. I sell neither soup nor... oh, just buy something.",
		"The colossus on the ice fields? Big fellow. Bigger appetite for drama. Stock up, friend.",
	],
	"peak": [
		"Careful, the counter is hot. Everything is hot. Welcome to Ember Peak!",
		"Ash Hounds singed my awning again. I charge them double. They never pay.",
		"Magma Imps love shiny gems. So do I. We have an understanding: I get the gems.",
		"A whetstone for the summit? The drake up there has very sharp opinions.",
		"Your shards shine brighter than my lava lamps. The mountain approves of you.",
		"Storms gather over the crater when the boss wakes. Take an elixir — weather insurance.",
	],
	"citadel": [
		"A customer in the Citadel? The Sentinels will be shocked. I, however, am delighted.",
		"Violet light, violet prices — reasonable ones, I promise.",
		"The Wardens buy in bulk and never haggle. You may haggle. A little.",
		"Almost all the shards gathered... the rune ring hums a happier tune these days.",
		"Final-boss special: potions, elixirs, and my very best good-luck smile. The smile is free.",
		"When the Ember Heart relights, I shall open a stall with a view. You will always be welcome there.",
	],

	"harbor": [
		"Mind the planks — the Tide Crabs redecorated. Potions are dry, I promise!",
		"A little fox with ember fur watches my stall. Brave thing. I leave it crumbs.",
		"Pearls, shards, gems — the tide brings me all sorts of treasure. And customers!",
		"The Leviathan out there sings at night. Terrible singing. Wonderful for business, somehow.",
		"Sea-glass lanterns, fresh potions, and my best harbor smile. What'll it be?",
		"Your lantern looks right at home here. The docks approve of you, knight.",
	],
	"library": [
		"Shhh — oh, it's you! The Page Wraiths gossip about your victories.",
		"Every potion comes with a free bookmark. Every bookmark comes with a free potion. Circle of life.",
		"The Ink Imps keep signing my ledger. Their handwriting is dreadful.",
		"A quiet shop for loud adventures. Elixirs are in the poetry section.",
		"Read any good quests lately? I stock the finest supplies for all of them.",
		"The last shelf holds the crown's tale. Mind the boss — he takes fines VERY seriously.",
	],
	"summit": [
		"Welcome to the top of the world! Mind the craters, they're still warm.",
		"Star Wolves stole my scarf. It looks better on them, honestly.",
		"Comet Sprites keep trying to pay with starlight. I accept gold. And gems. And starlight, fine.",
		"Almost there, knight. The crown's last piece glitters just above us.",
		"Hot potions for cold summits — that's my motto. Also my entire business plan.",
		"When the crown is mended, I'll open a stall under the stars. Front-row seats, friend.",
	],
	"generic": [
		"Welcome, traveller! Potions, elixirs, and fair prices — that is my whole philosophy.",
		"Another adventure, another restock. A wise knight prepares.",
		"Gems and shards welcome here. I polish them and think of faraway lands.",
		"You look stronger than last time. The road agrees with you.",
		"Every hero needs supplies. Every merchant needs heroes. We complete each other.",
		"Take your time. The road will wait — it is good at that.",
	],
}

# ---------------------------------------------------------------------------
# Boss taunts — 3 per boss kind (game_logic.gd boss rotation:
# boss_guardian / boss_frost / boss_storm). Kid-safe bluster, no cruelty.
# ---------------------------------------------------------------------------
const BOSS_TAUNTS := {
	"boss_guardian": [
		"NONE SHALL PASS! ...Well, almost none. You look determined, so we shall see!",
		"I have guarded this gate for a hundred years. My knees hurt, but my shield arm is ready!",
		"Turn back, little knight — or step forward and be measured! I do enjoy a good measuring.",
	],
	"boss_frost": [
		"FEEL THE CHILL OF FROSTFALL! Mind your toes — frostbite is terribly rude.",
		"You bring a lantern to MY snowfield? How thoughtful. I shall admire it... from over there.",
		"A thousand winters I have stood here. You are the first visitor to bring their own sunshine.",
	],

	"boss_tide": [
		"THE TIDE BOWS TO ME! Well, it splashes. Splashing is basically bowing. FACE THE SPLASH!",
		"Little knight, little lantern, little fox — the deep has been expecting you all!",
		"I have guarded these docks for a century. The crabs bring me snacks. BEHOLD MY SNACKS!",
	],
	"boss_star": [
		"THE STARS THEMSELVES WATCH THIS BATTLE! They brought popcorn. Probably. FACE ME!",
		"You climbed all this way for a crown piece? Admirable. Annoying, but admirable!",
		"I am the Warden of Starfall! My robe has pockets. In the pockets: DESTINY. And lint.",
	],
	"boss_storm": [
		"THE SKY ITSELF ROARS FOR ME! Mostly. Sometimes it is just the wind. TODAY IT ROARS!",
		"Little knight, little lantern — can you dance between lightning bolts? Let us find out!",
		"Storms follow me everywhere. I never pack an umbrella. BEHOLD MY CONFIDENCE!",
	],
}

# ---------------------------------------------------------------------------
# Battle-end flavour — 8 victory, 8 defeat. Pickers step by a stride coprime
# to the pool size, so consecutive battle counts never repeat a line and
# every line appears once per cycle.
# ---------------------------------------------------------------------------
const VICTORY_LINES := [
	"Ash raises the lantern high — another path made safe!",
	"The foe scampers off, thoroughly out-bonked. Victory!",
	"A cheerful spark pops from the lantern. The shards approve.",
	"Blade sheathed, chin up. That is how a knight does it.",
	"The land feels a little warmer already. Onward!",
	"Ash does a small victory hop. Knights are allowed.",
	"Somewhere, a bard is already rhyming your name with 'dash'.",
	"The ember light glows brighter. One step closer to home.",
]
const DEFEAT_LINES := [
	"Ash tumbles back, dizzy but unbowed. Rest, then try again!",
	"Oof. Even heroes need a breather — and maybe a potion.",
	"The lantern flickers, but it does not go out. Neither do you.",
	"A tactical retreat! The bards will call it a 'strategic pause'.",
	"Shake off the dust, knight. The road is patient.",
	"That one had your number. Next time, bring a bigger number.",
	"Every great knight has a story that starts with 'so there I was, flat on my back...'",
	"Rest at camp, mend your courage, and march back out.",
]

# ---------------------------------------------------------------------------
# Ending + credits
# ---------------------------------------------------------------------------
const ENDING_PANELS := [
	{
		"title": "The Heart Relit",
		"body": "With the last shard in place, the Ember Heart bloomed with warm light. It washed over the Citadel, down Ember Peak, across Frostfall Hollow, through the Whispering Caves, and into the Ashen Glade — and everywhere it touched, the paths grew bright and friendly again.",
		"icon": "flame",
	},
	{
		"title": "Peace Returns",
		"body": "The bosses, no longer grumpy in the dark, became guardians of their lands in truth. Slimes bounced home to their pond, goblins put the signposts back, and the merchant opened a stall with a view — just as promised.",
		"icon": "sun",
	},
	{
		"title": "The Knight's Promise",
		"body": "Ash hung the lantern in the Glade where every traveller could see it, and smiled. 'The light was never just in the Heart,' Ash said. 'It was in everyone who carried a spark home.' The five lands glowed on — and so did Ash.",
		"icon": "lantern",
	},
]
const ENDING_TEXT := "The Ember Heart is whole again, and its light warms all five lands. Ash, the young knight who carried every spark home, is a hero of the Glade, the Caves, the Hollow, the Peak, and the Citadel. Thank you for playing Ember Quest — the adventure continues whenever you wish to roam the bright roads again."


# ---------------------------------------------------------------------------
# v7 Chapter 2 — "The Shattered Crown"
# ---------------------------------------------------------------------------
const CHAPTER2_INTRO_PANELS := [
	{
		"title": "A Crown in Pieces",
		"body": "With the Ember Heart relit, an old sailor told Ash of another treasure: the Starfall Crown, whose light once guided ships home. When the Heart shattered, the crown broke too — its pieces scattered to a sunken harbor, a burned library, and a summit where stars fall.",
		"icon": "crown",
	},
	{
		"title": "Three New Lands",
		"body": "Beyond the Citadel lie three lands the Heart's light has only just reached. Tide Crabs pinch the harbor docks, Page Wraiths haunt the library stacks, and Star Wolves circle the summit craters. Each land guards a piece of the crown — and a mighty boss.",
		"icon": "map",
	},
	{
		"title": "A Small Brave Fox",
		"body": "At the Sunken Harbor, a little Ember Fox with fire-bright fur has been guarding the boats all alone. Free the harbor, and the fox will trot at Ash's side — a warm spark of courage for the road ahead. The second chapter begins!",
		"icon": "fox",
	},
]
const CHAPTER2_ENDING_PANELS := [
	{
		"title": "The Crown Mended",
		"body": "Piece by piece — harbor pearl, library gold, summit starlight — the Starfall Crown came together in Ash's hands. As the last piece clicked home, a gentle light rose into the sky and settled over all eight lands like a friendly constellation.",
		"icon": "crown",
	},
	{
		"title": "Ships Come Home",
		"body": "That night, every ship on the dark water saw the crown's light and steered safely home. The library's pages settled into quiet stories, the summit's craters cooled into gardens of glass flowers, and the harbor lanterns burned brighter than ever.",
		"icon": "ship",
	},
	{
		"title": "Two Lights, One Road",
		"body": "Ash placed the crown beside the Ember Heart, the little Ember Fox curled up between them, and the merchant — true to the promise — opened a stall with a view of both. 'We carried the sparks,' Ash said. 'Now the whole sky helps carry them too.'",
		"icon": "lantern",
	},
]
const CHAPTER2_ENDING_TEXT := "The Starfall Crown is whole, the Ember Heart burns bright, and all eight lands shine as one. Ash and the Ember Fox walk the bright roads together — thank you for playing Chapter 2 of Ember Quest!"

## True once the Summit boss quest is complete — the Chapter 2 ending trigger.
static func is_chapter2_complete(state: Dictionary) -> bool:
	return is_quest_completed(state, "summit_boss")


## Chapter (1 or 2) an area belongs to.
static func chapter_of_area(area_id: String) -> int:
	return 2 if ["harbor", "library", "summit"].has(normalize_area_id(area_id)) else 1

const CREDITS_LINES := [
	"EMBER QUEST",
	"A tiny 3D adventure of courage, lanterns, and ember shards.",
	"",
	"Made with Godot Engine (godotengine.org) — free and open source, MIT License.",
	"",
	"3D MODELS & PROPS (all CC0 1.0 Universal — public domain):",
	"KayKit Character Pack: Adventurers 1.0 by Kay Lousberg (KayKit) — hero knight and mage models.",
	"Quaternius Animated Monsters, RPG Characters, and Ultimate Animated Animals by Quaternius (quaternius.com) — slime, goblin, wolf, golem, imp, spider, and drake models. The Ember Fox companion is the Quaternius wolf retinted in ember orange (Chapter 2).",
	"Kenney Nature Kit 2.1 by Kenney (kenney.nl) — trees, rocks, and stage props.",
	"All models and props are CC0 1.0: free to use for any purpose, no attribution required — credited here with thanks. Full asset list and source URLs: ASSETS.md in the project.",
	"",
	"Sound effects generated in-engine; music and audio packs as listed in ASSETS.md.",
	"",
	"Designed and built with the CIOS team.",
	"Thank you for playing!",
]

# ---------------------------------------------------------------------------
# Area helpers
# ---------------------------------------------------------------------------

static func normalize_area_id(area_id: String) -> String:
	var id := area_id.strip_edges().to_lower()
	return String(AREA_ALIASES.get(id, id))


static func area_name(area_id: String) -> String:
	return String(AREA_NAMES.get(normalize_area_id(area_id), "Ashen Glade"))


static func area_intro(area_id: String) -> String:
	return String(AREA_INTROS.get(normalize_area_id(area_id), ""))


# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

static func default_state() -> Dictionary:
	var quests := {}
	for area_id in AREA_ORDER:
		for quest in AREA_QUESTS[area_id]:
			quests[String(quest["id"])] = {"progress": 0, "completed": false, "claimed": false}
	return {
		"version": STATE_VERSION,
		"intro_seen": false,
		"intro_skipped": false,
		"ending_seen": false,
		"chapter2_intro_seen": false,
		"chapter2_ending_seen": false,
		"battles": 0,
		"shop_visits": 0,
		"quests": quests,
	}


## Clean any loaded story dict (JSON floats, missing keys, unknown ids) into
## the v5 state shape. Unknown quest ids are dropped; progress is clamped
## to each quest's count; completed/claimed are made consistent
## (claimed implies completed implies progress == count).
static func normalize_state(raw: Variant) -> Dictionary:
	var state := default_state()
	if not (raw is Dictionary):
		return state
	var data: Dictionary = raw
	state["intro_seen"] = bool(data.get("intro_seen", false))
	state["intro_skipped"] = bool(data.get("intro_skipped", false))
	state["ending_seen"] = bool(data.get("ending_seen", false))
	state["chapter2_intro_seen"] = bool(data.get("chapter2_intro_seen", false))
	state["chapter2_ending_seen"] = bool(data.get("chapter2_ending_seen", false))
	state["battles"] = maxi(int(data.get("battles", 0)), 0)
	state["shop_visits"] = maxi(int(data.get("shop_visits", 0)), 0)
	var raw_quests: Variant = data.get("quests", {})
	if raw_quests is Dictionary:
		for area_id in AREA_ORDER:
			for quest in AREA_QUESTS[area_id]:
				var qid := String(quest["id"])
				var entry: Variant = raw_quests.get(qid, {})
				if entry is Dictionary:
					var progress := clampi(int(entry.get("progress", 0)), 0, int(quest["count"]))
					var completed := bool(entry.get("completed", false)) or progress >= int(quest["count"])
					if completed:
						progress = int(quest["count"])
					state["quests"][qid] = {
						"progress": progress,
						"completed": completed,
						"claimed": bool(entry.get("claimed", false)) and completed,
					}
	return state


static func should_show_intro(state: Dictionary) -> bool:
	return not bool(normalize_state(state).get("intro_seen", false))


static func mark_intro_seen(state: Dictionary, skipped: bool = false) -> Dictionary:
	var out := normalize_state(state)
	out["intro_seen"] = true
	out["intro_skipped"] = skipped
	return out


static func mark_ending_seen(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	out["ending_seen"] = true
	return out


static func mark_chapter2_intro_seen(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	out["chapter2_intro_seen"] = true
	return out


static func mark_chapter2_ending_seen(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	out["chapter2_ending_seen"] = true
	return out


## Chapter 2 intro trigger: Citadel boss quest done, intro not yet seen.
static func should_show_chapter2_intro(state: Dictionary) -> bool:
	var out := normalize_state(state)
	return is_finale_complete(out) and not bool(out.get("chapter2_intro_seen", false))


## True once the Citadel boss quest is complete — the ending trigger.
static func is_finale_complete(state: Dictionary) -> bool:
	return is_quest_completed(state, "citadel_boss")


static func note_battle(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	out["battles"] = int(out["battles"]) + 1
	return out


static func note_shop_visit(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	out["shop_visits"] = int(out["shop_visits"]) + 1
	return out


# ---------------------------------------------------------------------------
# Quest lookup / status
# ---------------------------------------------------------------------------

static func quest_by_id(quest_id: String) -> Dictionary:
	for area_id in AREA_ORDER:
		for quest in AREA_QUESTS[area_id]:
			if String(quest["id"]) == quest_id:
				return (quest as Dictionary).duplicate(true)
	return {}


static func quests_for_area(area_id: String) -> Array:
	var id := normalize_area_id(area_id)
	if not AREA_QUESTS.has(id):
		return []
	return (AREA_QUESTS[id] as Array).duplicate(true)


## Chain position of a quest within its area (0 hunt, 1 collect, 2 boss); -1 unknown.
static func quest_chain_index(quest_id: String) -> int:
	var quest := quest_by_id(quest_id)
	if quest.is_empty():
		return -1
	var chain: Array = AREA_QUESTS[String(quest["area"])]
	for i in chain.size():
		if String(chain[i]["id"]) == quest_id:
			return i
	return -1


static func quest_progress_of(state: Dictionary, quest_id: String) -> int:
	var clean := normalize_state(state)
	var entry: Dictionary = clean["quests"].get(quest_id, {})
	return int(entry.get("progress", 0))


static func is_quest_completed(state: Dictionary, quest_id: String) -> bool:
	var clean := normalize_state(state)
	var entry: Dictionary = clean["quests"].get(quest_id, {})
	return bool(entry.get("completed", false))


static func is_quest_claimed(state: Dictionary, quest_id: String) -> bool:
	var clean := normalize_state(state)
	var entry: Dictionary = clean["quests"].get(quest_id, {})
	return bool(entry.get("claimed", false))


## A quest is unlocked when every earlier quest in its chain is complete.
static func is_quest_unlocked(state: Dictionary, quest_id: String) -> bool:
	var quest := quest_by_id(quest_id)
	if quest.is_empty():
		return false
	var clean := normalize_state(state)
	var chain: Array = AREA_QUESTS[String(quest["area"])]
	for entry in chain:
		if String(entry["id"]) == quest_id:
			return true
		if not bool(clean["quests"][String(entry["id"])]["completed"]):
			return false
	return false


## Completed-but-unclaimed quest ids, in area/chain order.
static func claimable_quests(state: Dictionary) -> Array:
	var clean := normalize_state(state)
	var out: Array = []
	for area_id in AREA_ORDER:
		for quest in AREA_QUESTS[area_id]:
			var qid := String(quest["id"])
			var entry: Dictionary = clean["quests"][qid]
			if bool(entry["completed"]) and not bool(entry["claimed"]):
				out.append(qid)
	return out


## Total quests completed (0..15) and total ember shards counted toward
## collect quests — handy for a HUD / progress summary.
static func completed_quest_count(state: Dictionary) -> int:
	var clean := normalize_state(state)
	var n := 0
	for qid in clean["quests"]:
		if bool(clean["quests"][qid]["completed"]):
			n += 1
	return n


# ---------------------------------------------------------------------------
# Quest progress events (pure)
# ---------------------------------------------------------------------------
# Each returns {"state": new_state, "completed": [newly completed ids],
# "progressed": [ids whose progress rose]}. The input state is not mutated.

## Generic dispatcher. event: {"type": "victory", "enemy_id": ..., "area_id": ...,
## "shards": int, "is_boss": bool} or {"type": "boss_defeat", "area_id": ...}.
static func quest_progress(state: Dictionary, event: Dictionary) -> Dictionary:
	match String(event.get("type", "")):
		"victory":
			return on_victory(state, String(event.get("enemy_id", "")),
				String(event.get("area_id", "")), int(event.get("shards", SHARDS_PER_VICTORY)),
				bool(event.get("is_boss", false)))
		"boss_defeat":
			return on_boss_defeat(state, String(event.get("area_id", "")))
	return {"state": normalize_state(state), "completed": [], "progressed": []}


## A battle victory over enemy_id in area_id. Counts toward the area's hunt
## quest when the foe matches its target, and adds shard_gain to the collect
## quest. With is_boss, also counts as a boss defeat. Chain gating: only
## quests unlocked BEFORE this event gain progress.
static func on_victory(state: Dictionary, enemy_id: String, area_id: String, shard_gain: int = SHARDS_PER_VICTORY, is_boss: bool = false) -> Dictionary:
	var before := normalize_state(state)
	var out := normalize_state(state)
	var area := normalize_area_id(area_id)
	var completed: Array = []
	var progressed: Array = []
	if AREA_QUESTS.has(area):
		for quest in AREA_QUESTS[area]:
			var qid := String(quest["id"])
			if not _unlocked_in(before, qid):
				continue
			var gain := 0
			match String(quest["type"]):
				"hunt":
					if enemy_id == String(quest["target"]):
						gain = 1
				"collect_shards":
					gain = maxi(shard_gain, 0)
				"boss":
					if is_boss:
						gain = 1
			if gain > 0:
				_apply_gain(out, quest, gain, completed, progressed)
	return {"state": out, "completed": completed, "progressed": progressed}


## The area's boss was defeated. Completes the boss quest when it is
## unlocked (hunt + collect already done); also drops BOSS_SHARD_DROP shards
## toward the collect quest when that quest is unlocked.
static func on_boss_defeat(state: Dictionary, area_id: String, boss_id: String = "") -> Dictionary:
	return on_victory(state, boss_id, area_id, BOSS_SHARD_DROP, true)


static func _unlocked_in(clean_state: Dictionary, quest_id: String) -> bool:
	var quest := quest_by_id(quest_id)
	if quest.is_empty():
		return false
	var chain: Array = AREA_QUESTS[String(quest["area"])]
	for entry in chain:
		if String(entry["id"]) == quest_id:
			return true
		if not bool(clean_state["quests"][String(entry["id"])]["completed"]):
			return false
	return false


static func _apply_gain(state: Dictionary, quest: Dictionary, gain: int, completed: Array, progressed: Array) -> void:
	var qid := String(quest["id"])
	var entry: Dictionary = state["quests"][qid]
	if bool(entry["completed"]):
		return
	var new_progress := mini(int(entry["progress"]) + gain, int(quest["count"]))
	if new_progress == int(entry["progress"]):
		return
	entry["progress"] = new_progress
	progressed.append(qid)
	if new_progress >= int(quest["count"]):
		entry["completed"] = true
		completed.append(qid)


# ---------------------------------------------------------------------------
# Rewards
# ---------------------------------------------------------------------------

## Claim a completed quest's reward — exactly once.
## Returns {"ok", "state", "reward": {gold, gems, potions}, "message"}.
## On failure the returned state equals the normalized input.
static func claim_reward(state: Dictionary, quest_id: String) -> Dictionary:
	var out := normalize_state(state)
	var quest := quest_by_id(quest_id)
	if quest.is_empty():
		return {"ok": false, "state": out, "reward": {"gold": 0, "gems": 0, "potions": 0},
			"message": "Unknown quest."}
	var entry: Dictionary = out["quests"][quest_id]
	if not bool(entry["completed"]):
		return {"ok": false, "state": out, "reward": {"gold": 0, "gems": 0, "potions": 0},
			"message": "Quest not complete yet: %s" % String(quest["title"])}
	if bool(entry["claimed"]):
		return {"ok": false, "state": out, "reward": {"gold": 0, "gems": 0, "potions": 0},
			"message": "Reward already claimed: %s" % String(quest["title"])}
	entry["claimed"] = true
	var reward: Dictionary = (quest["reward"] as Dictionary).duplicate()
	return {"ok": true, "state": out, "reward": reward,
		"message": "Quest complete: %s! +%d gold, +%d gems, +%d potion(s)." % [
			String(quest["title"]), int(reward["gold"]), int(reward["gems"]), int(reward["potions"])]}


## Claim every claimable reward at once. Returns {"state", "claimed": [ids],
## "reward": summed reward, "messages": [String]}.
static func claim_all_rewards(state: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	var claimed: Array = []
	var messages: Array = []
	var total := {"gold": 0, "gems": 0, "potions": 0}
	for qid in claimable_quests(out):
		var res := claim_reward(out, String(qid))
		if res["ok"]:
			out = res["state"]
			claimed.append(String(qid))
			messages.append(String(res["message"]))
			for key in total:
				total[key] = int(total[key]) + int(res["reward"][key])
	return {"state": out, "claimed": claimed, "reward": total, "messages": messages}


## Add a reward to a hero Dictionary in place (GameLogic hero shape) and
## return it. quests_completed is bumped by quest_count when provided.
static func apply_reward_to_hero(hero: Dictionary, reward: Dictionary, quest_count: int = 1) -> Dictionary:
	hero["gold"] = int(hero.get("gold", 0)) + int(reward.get("gold", 0))
	hero["gems"] = int(hero.get("gems", 0)) + int(reward.get("gems", 0))
	hero["potions"] = int(hero.get("potions", 0)) + int(reward.get("potions", 0))
	hero["quests_completed"] = int(hero.get("quests_completed", 0)) + maxi(quest_count, 0)
	return hero


# ---------------------------------------------------------------------------
# Dialogue pickers
# ---------------------------------------------------------------------------

## Merchant line for an area (unknown area -> generic pool). seed rotates
## through the pool with a coprime stride: consecutive seeds never repeat.
static func merchant_line(area_id: String, seed: int) -> String:
	var pool: Array = MERCHANT_LINES.get(normalize_area_id(area_id), MERCHANT_LINES["generic"])
	return String(pool[_pick_index(seed, pool.size(), 5)])


static func merchant_lines_for(area_id: String) -> Array:
	var pool: Array = MERCHANT_LINES.get(normalize_area_id(area_id), MERCHANT_LINES["generic"])
	return pool.duplicate()


## Boss kind id for a bosses-defeated count (mirrors GameLogic.boss_kind_id).
static func boss_kind_id(bosses_defeated_count: int, area_id: String = "") -> String:
	# v7: Chapter 2 areas rotate tide/star (mirrors GameLogic.boss_kind_id).
	if ["harbor", "library", "summit"].has(normalize_area_id(area_id)):
		return "boss_tide" if bosses_defeated_count % 2 == 0 else "boss_star"
	match posmod(bosses_defeated_count, 3):
		1:
			return "boss_frost"
		2:
			return "boss_storm"
		_:
			return "boss_guardian"


## Taunt for a boss kind id ("boss_guardian" | "boss_frost" | "boss_storm";
## unknown kinds fall back to the guardian). seed rotates without repeats.
static func boss_taunt(boss_id: String, seed: int) -> String:
	var pool: Array = BOSS_TAUNTS.get(boss_id, BOSS_TAUNTS["boss_guardian"])
	return String(pool[_pick_index(seed, pool.size(), 2)])


static func boss_taunts_for(boss_id: String) -> Array:
	var pool: Array = BOSS_TAUNTS.get(boss_id, BOSS_TAUNTS["boss_guardian"])
	return pool.duplicate()


## Seeded by battle count (note_battle / hero total_victories): consecutive
## counts give different lines, and every line appears once per cycle.
static func victory_line(battle_count: int) -> String:
	return String(VICTORY_LINES[_pick_index(battle_count, VICTORY_LINES.size(), 5)])


static func defeat_line(battle_count: int) -> String:
	return String(DEFEAT_LINES[_pick_index(battle_count, DEFEAT_LINES.size(), 3)])


## Index = (seed * stride + seed / size) mod size. The seed/size term keeps
## later cycles from replaying the first cycle's order; the stride (coprime
## to size for our pools: 5,3 vs 8; 5 vs 6; 2 vs 3) guarantees no two
## consecutive seeds land on the same line.
static func _pick_index(seed: int, size: int, stride: int) -> int:
	if size <= 1:
		return 0
	var s := posmod(seed, size * 1024)
	return posmod(s * stride + (s / size) * 2, size)


# ---------------------------------------------------------------------------
# Quest log
# ---------------------------------------------------------------------------

## Display rows grouped by area: an area header, then one row per quest —
## "✓ Title — reward claimed", "★ Title — complete! Claim: ...",
## "• Title — progress 2/3", or "• Title — locked (finish the quest above)".
static func quest_log_lines(state: Dictionary) -> Array:
	var clean := normalize_state(state)
	var lines: Array = []
	for area_id in AREA_ORDER:
		lines.append(String(AREA_NAMES[area_id]))
		lines.append_array(quest_log_lines_for_area(clean, String(area_id)))
	return lines


static func quest_log_lines_for_area(state: Dictionary, area_id: String) -> Array:
	var clean := normalize_state(state)
	var lines: Array = []
	for quest in quests_for_area(area_id):
		var qid := String(quest["id"])
		var entry: Dictionary = clean["quests"][qid]
		var title := String(quest["title"])
		if bool(entry["claimed"]):
			lines.append("✓ %s — done, reward claimed" % title)
		elif bool(entry["completed"]):
			lines.append("★ %s — complete! Claim: %s" % [title, _reward_text(quest["reward"])])
		elif _unlocked_in(clean, qid):
			lines.append("• %s — %s (%d/%d)" % [title, _objective_text(quest),
				int(entry["progress"]), int(quest["count"])])
		else:
			lines.append("• %s — locked (finish the quest above first)" % title)
	return lines


static func _objective_text(quest: Dictionary) -> String:
	match String(quest["type"]):
		"hunt":
			return "Defeat %s" % _enemy_display_name(String(quest["target"]))
		"collect_shards":
			return "Collect ember shards"
		"boss":
			return "Defeat the %s boss" % area_name(String(quest["area"]))
	return String(quest["title"])


static func _reward_text(reward: Dictionary) -> String:
	var parts: Array = []
	if int(reward.get("gold", 0)) > 0:
		parts.append("%d gold" % int(reward["gold"]))
	if int(reward.get("gems", 0)) > 0:
		parts.append("%d gems" % int(reward["gems"]))
	if int(reward.get("potions", 0)) > 0:
		parts.append("%d potion(s)" % int(reward["potions"]))
	return ", ".join(parts) if not parts.is_empty() else "a warm glow"


## Family id -> display name for hunt objectives (game_logic.gd ENEMY_FAMILIES).
static func _enemy_display_name(enemy_id: String) -> String:
	match enemy_id:
		"moss_slime":
			return "Moss Slimes"
		"cave_goblin":
			return "Cave Goblins"
		"frost_wolf":
			return "Frost Wolves"
		"ash_hound":
			return "Ash Hounds"
		"citadel_sentinel":
			return "Citadel Sentinels"
	return enemy_id.replace("_", " ").capitalize()
