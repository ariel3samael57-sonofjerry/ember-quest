package com.emberquest.game

import org.json.JSONArray
import org.json.JSONObject

/**
 * Pure JSON encode/decode for GameState saves (schema v10).
 * Split out of SaveStore so the round-trip can be unit-tested without Android/DataStore.
 * Decoding is defensive: malformed payloads return null (caller treats as corrupt),
 * and decoded states pass through GameStateValidator.sanitize before use.
 */
object SaveCodec {

    fun encode(state: GameState): String {
        val root = JSONObject()
        val h = state.hero
        root.put("schemaVersion", 10)
        root.put("hero", JSONObject().apply {
            put("name", h.name); put("level", h.level); put("hp", h.hp); put("maxHp", h.maxHp)
            put("attack", h.attack); put("defense", h.defense); put("gold", h.gold); put("gems", h.gems)
            put("potions", h.potions); put("xp", h.xp); put("weapon", h.weapon); put("armor", h.armor)
            put("shards", h.shards); put("questsCompleted", h.questsCompleted); put("totalVictories", h.totalVictories)
            put("weaponRarity", h.weaponRarity); put("armorRarity", h.armorRarity)
            put("skillPoints", h.skillPoints); put("powerRank", h.powerRank); put("vitalityRank", h.vitalityRank); put("wardRank", h.wardRank); put("flameRank", h.flameRank); put("weaponUpgradeLevel", h.weaponUpgradeLevel); put("armorUpgradeLevel", h.armorUpgradeLevel); put("weaponTemperLevel", h.weaponTemperLevel); put("armorTemperLevel", h.armorTemperLevel)
        })
        root.put("inventory", JSONObject().apply { state.inventory.forEach { (k, v) -> put(k, v) } })
        root.put("quests", JSONArray().apply { state.quests.forEach { q -> put(JSONObject().apply {
            put("id", q.id); put("title", q.title); put("description", q.description); put("goal", q.goal)
            put("progress", q.progress); put("rewardGold", q.rewardGold); put("rewardGems", q.rewardGems); put("claimed", q.claimed)
            put("prerequisite", q.prerequisite); put("branch", q.branch)
        }) } })
        root.put("dayStamp", state.dayStamp); root.put("dailyClaimed", state.dailyClaimed)
        root.put("currentArea", state.currentArea); root.put("selectedBranch", state.selectedBranch)
        root.put("craftedItems", JSONArray(state.craftedItems))
        root.put("bossesDefeated", state.bossesDefeated); root.put("storyChapter", state.storyChapter); root.put("tutorialSeen", state.tutorialSeen)
        root.put("largeText", state.largeText); root.put("highContrast", state.highContrast); root.put("criticalChance", state.criticalChance); root.put("dodgeChance", state.dodgeChance); root.put("heroChillTurns", state.heroChillTurns); root.put("heroShockTurns", state.heroShockTurns)
        root.put("enemyBurnTurns", state.enemyBurnTurns); root.put("enemyTurnCount", state.enemyTurnCount); root.put("soundEnabled", state.soundEnabled)
        return root.toString()
    }

    fun hasReadableStructure(rawValue: String): Boolean = runCatching {
        val candidate = JSONObject(rawValue)
        candidate.getJSONObject("hero")
        val candidateQuests = candidate.optJSONArray("quests")
        if (candidateQuests != null) for (index in 0 until candidateQuests.length()) {
            val q = candidateQuests.getJSONObject(index)
            q.getString("id"); q.getString("title"); q.getString("description")
            q.getInt("goal"); q.getInt("progress"); q.getInt("rewardGold"); q.getInt("rewardGems")
        }
    }.isSuccess

    /** Returns the sanitized state, or null if the payload cannot be parsed. */
    fun decode(raw: String): GameState? {
        val parsed = runCatching {
            val root = JSONObject(raw); val o = root.getJSONObject("hero")
            val hero = Hero(name=o.optString("name","Ash the Wanderer"), level=o.optInt("level",1), hp=o.optInt("hp",100),
                maxHp=o.optInt("maxHp",100), attack=o.optInt("attack",18), defense=o.optInt("defense",5),
                gold=o.optInt("gold",0), gems=o.optInt("gems",10), potions=o.optInt("potions",2), xp=o.optInt("xp",0),
                weapon=o.optString("weapon","Traveler's Blade"), armor=o.optString("armor","Worn Leather"),
                shards=o.optInt("shards",0), questsCompleted=o.optInt("questsCompleted",0), totalVictories=o.optInt("totalVictories",0),
                weaponRarity=o.optString("weaponRarity", if (o.optString("weapon") == "Flamebrand") "Rare" else "Common"),
                armorRarity=o.optString("armorRarity","Common"), skillPoints=o.optInt("skillPoints",0),
                powerRank=o.optInt("powerRank",0), vitalityRank=o.optInt("vitalityRank",0), wardRank=o.optInt("wardRank",0), flameRank=o.optInt("flameRank",0), weaponUpgradeLevel=o.optInt("weaponUpgradeLevel",0).coerceIn(0,3), armorUpgradeLevel=o.optInt("armorUpgradeLevel",0).coerceIn(0,3), weaponTemperLevel=o.optInt("weaponTemperLevel",0).coerceIn(0,10_000), armorTemperLevel=o.optInt("armorTemperLevel",0).coerceIn(0,10_000))
            val invObj = root.optJSONObject("inventory") ?: JSONObject()
            val inv = mutableMapOf<String,Int>()
            listOf("Slime Core","Goblin Ear","Ember Fur","Obsidian Shard","Frost Core","Storm Scale","Frost Crystal","Storm Essence","Ancient Rune","Warden Plate","Moonleaf").forEach { inv[it] = invObj.optInt(it,0) }
            val qArray = root.optJSONArray("quests") ?: JSONArray()
            val defaults = defaultQuests()
            val loaded = (0 until qArray.length()).map { i ->
                val q = qArray.getJSONObject(i)
                Quest(q.getString("id"), q.getString("title"), q.getString("description"), q.getInt("goal"),
                    q.getInt("progress"), q.getInt("rewardGold"), q.getInt("rewardGems"), q.optBoolean("claimed",false),
                    q.optString("prerequisite",""), q.optString("branch",""))
            }
            val quests = defaults.map { d -> loaded.firstOrNull { it.id == d.id } ?: d }
            val area = root.optString("currentArea","glade").takeIf { id -> WorldMap.areas.any { it.id == id } } ?: "glade"
            val craftedArray = root.optJSONArray("craftedItems") ?: JSONArray()
            val savedCrafted = (0 until craftedArray.length()).map { craftedArray.getString(it) }
            // Older versions did not always record purchased Flamebrand in craftedItems.
            val inferredOwned = listOf(hero.weapon.takeIf { it in listOf("Flamebrand", "Starforged Blade", "Stormcaller Edge") },
                hero.armor.takeIf { it in listOf("Emberguard Armor", "Frostward Charm", "Windrunner Mantle") }).filterNotNull()
            val crafted = (savedCrafted + inferredOwned).distinct()
            // Do not coerce hp against maxHp here: a malformed save (maxHp < 0) would throw
            // and discard the whole save as corrupt. GameStateValidator.sanitize below clamps
            // maxHp into a valid range first, then hp against it.
            GameState(hero=hero, enemy=BattleEngine.nextEnemy(hero.level,area),
                battleLog=listOf("Save restored. Continue your adventure."), inventory=inv, quests=quests,
                dayStamp=root.optString("dayStamp",""), dailyClaimed=root.optBoolean("dailyClaimed",false),
                currentArea=area, selectedBranch=root.optString("selectedBranch",""), craftedItems=crafted,
                bossesDefeated=root.optInt("bossesDefeated",0), storyChapter=root.optInt("storyChapter",0).coerceIn(0,2), tutorialSeen=root.optBoolean("tutorialSeen",false),
                largeText=root.optBoolean("largeText",false), highContrast=root.optBoolean("highContrast",false),
                enemyBurnTurns=0, enemyTurnCount=0, soundEnabled=root.optBoolean("soundEnabled",true),
                quickStrikeCooldown=0, fireburstCooldown=0, evadeCooldown=0, evading=false, playerActionCount=0, criticalChance=root.optDouble("criticalChance",0.15).coerceIn(0.0,0.50), dodgeChance=root.optDouble("dodgeChance",0.10).coerceIn(0.0,0.40), heroChillTurns=0, heroShockTurns=0)
        }.getOrNull() ?: return null
        return GameStateValidator.sanitize(parsed)
    }
}
