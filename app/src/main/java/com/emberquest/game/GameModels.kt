package com.emberquest.game

data class Hero(
    val name: String = "Ash the Wanderer", val level: Int = 1, val hp: Int = 100, val maxHp: Int = 100,
    val attack: Int = 18, val defense: Int = 5, val gold: Int = 0, val gems: Int = 10,
    val potions: Int = 2, val xp: Int = 0, val weapon: String = "Traveler's Blade", val armor: String = "Worn Leather",
    val shards: Int = 0, val questsCompleted: Int = 0, val totalVictories: Int = 0,
    val weaponRarity: String = "Common", val armorRarity: String = "Common",
    val skillPoints: Int = 0, val powerRank: Int = 0, val vitalityRank: Int = 0, val wardRank: Int = 0, val flameRank: Int = 0,
    val weaponUpgradeLevel: Int = 0, val armorUpgradeLevel: Int = 0,
    val weaponTemperLevel: Int = 0, val armorTemperLevel: Int = 0
)

data class Enemy(val name: String, val hp: Int, val maxHp: Int, val attack: Int, val defense: Int,
                 val goldReward: Int, val xpReward: Int, val drop: String, val isBoss: Boolean = false,
                 val bonusDrop: String = "", val bonusDropChance: Double = 0.0)

data class Quest(val id: String, val title: String, val description: String, val goal: Int, val progress: Int,
                 val rewardGold: Int, val rewardGems: Int, val claimed: Boolean = false,
                 val prerequisite: String = "", val branch: String = "")

data class Area(val id: String, val name: String, val subtitle: String, val unlockVictories: Int, val enemyScale: Int)

object WorldMap {
    val areas = listOf(
        Area("glade", "Ashen Glade", "A quiet forest with restless slimes.", 0, 0),
        Area("caves", "Whispering Caves", "Goblin scouts guard the crystal seams.", 3, 2),
        Area("ridge", "Ember Ridge", "Ash storms hide fierce fire-beasts.", 7, 4),
        Area("citadel", "Obsidian Citadel", "A shattered fortress full of elite foes.", 13, 7)
    )
}

data class GameState(
    val hero: Hero = Hero(),
    val enemy: Enemy = Enemy("Moss Slime", 36, 36, 9, 2, 12, 18, "Slime Core"),
    val battleLog: List<String> = listOf("You enter the Ashen Glade. A Moss Slime blocks the path."),
    val battleOver: Boolean = false, val victory: Boolean = false, val defending: Boolean = false,
    val inventory: Map<String, Int> = mapOf("Slime Core" to 0, "Goblin Ear" to 0, "Ember Fur" to 0, "Obsidian Shard" to 0, "Frost Core" to 0, "Storm Scale" to 0, "Frost Crystal" to 0, "Storm Essence" to 0, "Ancient Rune" to 0, "Warden Plate" to 0, "Moonleaf" to 0),
    val quests: List<Quest> = defaultQuests(),
    val dayStamp: String = "", val dailyClaimed: Boolean = false,
    val currentArea: String = "glade", val selectedBranch: String = "", val craftedItems: List<String> = emptyList(),
    val bossesDefeated: Int = 0, val tutorialSeen: Boolean = false, val largeText: Boolean = false, val highContrast: Boolean = false,
    val enemyBurnTurns: Int = 0, val enemyTurnCount: Int = 0, val soundEnabled: Boolean = true,
    val quickStrikeCooldown: Int = 0, val fireburstCooldown: Int = 0, val evadeCooldown: Int = 0, val evading: Boolean = false, val playerActionCount: Int = 0,
    val criticalChance: Double = 0.15, val dodgeChance: Double = 0.10, val heroChillTurns: Int = 0, val heroShockTurns: Int = 0, val storyChapter: Int = 0
)

fun defaultQuests() = listOf(
    Quest("first_blood", "First Blood", "Win 1 encounter", 1, 0, 25, 2),
    Quest("slime_hunter", "Slime Hunter", "Win 3 encounters", 3, 0, 50, 3, prerequisite = "first_blood"),
    Quest("supply_run", "Supply Run", "Own 3 potions", 3, 0, 30, 0),
    Quest("cave_path", "The Crystal Trail", "Choose a path and win 3 encounters", 3, 0, 65, 2, prerequisite = "slime_hunter", branch = "crystal"),
    Quest("ridge_path", "The Ashen Oath", "Choose a path and win 3 encounters", 3, 0, 65, 2, prerequisite = "slime_hunter", branch = "ember"),
    Quest("boss_slayer", "The Crown Breaker", "Defeat a regional boss", 1, 0, 100, 5),
    Quest("relic_hunter", "Relic Hunter", "Find 3 Ancient Runes", 3, 0, 80, 3),
    Quest("elite_breaker", "Elite Breaker", "Defeat 3 elite encounters", 3, 0, 90, 4),
    Quest("story_beacon", "The Broken Beacon", "Complete the first story encounter", 1, 0, 60, 2),
    Quest("story_gate", "The Sealed Gate", "Complete the second story encounter", 1, 0, 100, 4, prerequisite = "story_beacon")
)

enum class PlayerAction { ATTACK, QUICK_STRIKE, FIREBURST, EVADE, DEFEND, POTION }
