package com.emberquest.game

/** Defensive normalization for local save data and malformed in-memory state. */
object GameStateValidator {
    fun sanitize(input: GameState): GameState {
        val rawHero = input.hero
        val maxHp = rawHero.maxHp.coerceIn(1, 1_000_000)
        val hero = rawHero.copy(
            name = rawHero.name.trim().take(40).ifBlank { "Ash the Wanderer" },
            level = rawHero.level.coerceIn(1, 10_000),
            maxHp = maxHp,
            hp = rawHero.hp.coerceIn(0, maxHp),
            attack = rawHero.attack.coerceIn(1, 1_000_000),
            defense = rawHero.defense.coerceIn(0, 1_000_000),
            gold = rawHero.gold.coerceIn(0, Int.MAX_VALUE),
            gems = rawHero.gems.coerceIn(0, Int.MAX_VALUE),
            potions = rawHero.potions.coerceIn(0, 100_000),
            xp = rawHero.xp.coerceIn(0, Int.MAX_VALUE),
            shards = rawHero.shards.coerceIn(0, Int.MAX_VALUE),
            questsCompleted = rawHero.questsCompleted.coerceIn(0, 1_000_000),
            totalVictories = rawHero.totalVictories.coerceIn(0, Int.MAX_VALUE),
            skillPoints = rawHero.skillPoints.coerceIn(0, 100_000),
            powerRank = rawHero.powerRank.coerceIn(0, 3),
            vitalityRank = rawHero.vitalityRank.coerceIn(0, 3),
            wardRank = rawHero.wardRank.coerceIn(0, 3),
            flameRank = rawHero.flameRank.coerceIn(0, 3),
            weaponUpgradeLevel = rawHero.weaponUpgradeLevel.coerceIn(0, 3),
            armorUpgradeLevel = rawHero.armorUpgradeLevel.coerceIn(0, 3),
            weaponTemperLevel = rawHero.weaponTemperLevel.coerceIn(0, 10_000),
            armorTemperLevel = rawHero.armorTemperLevel.coerceIn(0, 10_000)
        )
        val maxEnemyHp = input.enemy.maxHp.coerceIn(1, 1_000_000)
        val enemy = input.enemy.copy(
            name = input.enemy.name.trim().take(80).ifBlank { "Unknown Foe" },
            maxHp = maxEnemyHp,
            hp = input.enemy.hp.coerceIn(0, maxEnemyHp),
            attack = input.enemy.attack.coerceIn(0, 1_000_000),
            defense = input.enemy.defense.coerceIn(0, 1_000_000),
            goldReward = input.enemy.goldReward.coerceIn(0, Int.MAX_VALUE),
            xpReward = input.enemy.xpReward.coerceIn(0, Int.MAX_VALUE),
            bonusDropChance = finiteClamp(input.enemy.bonusDropChance, 0.0, 1.0)
        )
        val inventory = input.inventory.mapValues { (_, amount) -> amount.coerceAtLeast(0) }
        val defaults = defaultQuests()
        val questsById = input.quests.associateBy { it.id }
        val quests = defaults.map { default ->
            val q = questsById[default.id] ?: default
            val goal = q.goal.coerceAtLeast(1)
            q.copy(goal = goal, progress = q.progress.coerceIn(0, goal),
                rewardGold = q.rewardGold.coerceAtLeast(0), rewardGems = q.rewardGems.coerceAtLeast(0))
        }
        val areaId = input.currentArea.takeIf { id -> WorldMap.areas.any { it.id == id } } ?: "glade"
        return input.copy(
            hero = hero,
            enemy = enemy,
            battleLog = input.battleLog.takeLast(8).map { it.take(240) },
            inventory = inventory,
            quests = quests,
            currentArea = areaId,
            selectedBranch = input.selectedBranch.takeIf { it == "crystal" || it == "ember" } ?: "",
            craftedItems = input.craftedItems.distinct().take(100),
            bossesDefeated = input.bossesDefeated.coerceIn(0, Int.MAX_VALUE),
            storyChapter = input.storyChapter.coerceIn(0, 2),
            enemyBurnTurns = input.enemyBurnTurns.coerceIn(0, 100),
            enemyTurnCount = input.enemyTurnCount.coerceIn(0, Int.MAX_VALUE),
            quickStrikeCooldown = input.quickStrikeCooldown.coerceIn(0, 100),
            fireburstCooldown = input.fireburstCooldown.coerceIn(0, 100),
            evadeCooldown = input.evadeCooldown.coerceIn(0, 100),
            playerActionCount = input.playerActionCount.coerceIn(0, Int.MAX_VALUE),
            criticalChance = finiteClamp(input.criticalChance, 0.0, 0.50),
            dodgeChance = finiteClamp(input.dodgeChance, 0.0, 0.40),
            heroChillTurns = input.heroChillTurns.coerceIn(0, 100),
            heroShockTurns = input.heroShockTurns.coerceIn(0, 100)
        )
    }

    private fun finiteClamp(value: Double, min: Double, max: Double): Double =
        if (value.isFinite()) value.coerceIn(min, max) else min
}
