package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test

class BattleEngineTest {
    @Test fun attackReducesEnemyHpAndEnemyResponds() {
        val state = GameState()
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertEquals(20, result.enemy.hp)
        assertEquals(96, result.hero.hp)
        assertFalse(result.battleOver)
    }

    @Test fun potionHealsAndConsumesOne() {
        val state = GameState(hero=Hero(hp=50,potions=1))
        val result = BattleEngine.act(state, PlayerAction.POTION) { 0.99 }
        // A potion heals 35 HP, then the living enemy still takes a turn.
        val afterHeal = 50 + 35
        val enemyDamage = (state.enemy.attack - state.hero.defense).coerceAtLeast(1)
        assertEquals(afterHeal - enemyDamage, result.hero.hp)
        assertEquals(0, result.hero.potions)
    }

    @Test fun questRewardCanOnlyBeClaimedOnce() {
        val state = GameState(quests=GameState().quests.map { if(it.id=="first_blood") it.copy(progress=1) else it })
        val once = BattleEngine.claimQuest(state,"first_blood")
        val twice = BattleEngine.claimQuest(once,"first_blood")
        assertEquals(25, once.hero.gold)
        assertEquals(25, twice.hero.gold)
    }

    @Test fun gemWeaponCanOnlyBeBoughtOnce() {
        val state = GameState(hero=Hero(gems=10))
        val once = BattleEngine.equipWeapon(state)
        val twice = BattleEngine.equipWeapon(once)
        assertEquals(5, once.hero.gems)
        assertEquals(5, twice.hero.gems)
        assertEquals(23, once.hero.attack)
    }
    @Test fun bossChallengeRequiresThreeVictoriesAndAddsBonusReward() {
        val locked = BattleEngine.challengeBoss(GameState())
        assertFalse(locked.enemy.isBoss)
        val ready = GameState(hero = Hero(totalVictories = 3, gold = 0), battleOver = true, victory = true)
        val challenged = BattleEngine.challengeBoss(ready)
        assertTrue(challenged.enemy.isBoss)
        val defeated = BattleEngine.act(challenged.copy(enemy = challenged.enemy.copy(hp = 1, defense = 0)), PlayerAction.ATTACK) { 0.99 }
        assertTrue(defeated.battleOver)
        assertTrue(defeated.victory)
        assertEquals(1, defeated.bossesDefeated)
        assertTrue(defeated.hero.gold >= challenged.enemy.goldReward + 75)
    }

    @Test fun accessibilitySettingsPersistInGameStateAndTutorialCanBeDismissed() {
        val initial = GameState()
        val updated = BattleEngine.setHighContrast(BattleEngine.setLargeText(initial, true), true)
        assertTrue(updated.largeText)
        assertTrue(updated.highContrast)
        assertTrue(BattleEngine.setTutorialSeen(updated).tutorialSeen)
    }

    @Test fun skillPointUnlocksPowerAndCannotBeSpentTwiceWithoutPoints() {
        val state = GameState(hero = Hero(skillPoints = 1, attack = 18))
        val unlocked = BattleEngine.purchaseSkill(state, "power")
        assertEquals(0, unlocked.hero.skillPoints)
        assertEquals(20, unlocked.hero.attack)
        assertEquals(1, unlocked.hero.powerRank)
        val blocked = BattleEngine.purchaseSkill(unlocked, "ward")
        assertEquals(0, blocked.hero.wardRank)
    }

    @Test fun vitalityIncreasesCurrentAndMaximumHealth() {
        val state = GameState(hero = Hero(skillPoints = 1, hp = 70, maxHp = 100))
        val result = BattleEngine.purchaseSkill(state, "vitality")
        assertEquals(110, result.hero.maxHp)
        assertEquals(80, result.hero.hp)
    }

    @Test fun flameMasteryAppliesDamageOverTimeWithoutSkippingEnemyTurn() {
        val state = GameState(hero = Hero(flameRank = 1), enemy = Enemy("Test Slime", 36, 36, 9, 2, 12, 18, "Slime Core"))
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertEquals(2, result.enemyBurnTurns)
        assertTrue(result.battleLog.any { it.contains("Burn deals") })
        assertTrue(result.hero.hp < state.hero.hp)
    }

    @Test fun bossUsesCinderNovaOnThirdEnemyTurn() {
        val boss = Enemy("Guardian", 300, 300, 12, 0, 70, 55, "Obsidian Shard", isBoss = true)
        val state = GameState(hero = Hero(hp = 100, maxHp = 100, defense = 0), enemy = boss, enemyTurnCount = 2)
        val result = BattleEngine.act(state, PlayerAction.DEFEND) { 0.99 }
        assertTrue(result.battleLog.any { it.contains("CINDER NOVA") })
        assertEquals(3, result.enemyTurnCount)
    }

    @Test fun soundSettingCanBeDisabled() {
        assertFalse(BattleEngine.setSoundEnabled(GameState(), false).soundEnabled)
    }

    @Test fun quickStrikeDealsEnhancedDamageAndStartsCooldown() {
        val state = GameState(hero = Hero(attack = 18), enemy = Enemy("Training Slime", 100, 100, 1, 2, 1, 1, "Slime Core"))
        val result = BattleEngine.act(state, PlayerAction.QUICK_STRIKE) { 0.99 }
        assertEquals(72, result.enemy.hp)
        assertEquals(2, result.quickStrikeCooldown)
    }

    @Test fun fireburstAppliesBurnAndCooldown() {
        val state = GameState(hero = Hero(attack = 18), enemy = Enemy("Training Slime", 100, 100, 1, 2, 1, 1, "Slime Core"))
        val result = BattleEngine.act(state, PlayerAction.FIREBURST) { 0.99 }
        assertEquals(3, result.enemyBurnTurns)
        assertEquals(3, result.fireburstCooldown)
        assertTrue(result.battleLog.any { it.contains("Fireburst ignites") })
    }

    @Test fun evasiveRollDodgesNextEnemyStrike() {
        val state = GameState(hero = Hero(hp = 100, maxHp = 100, defense = 0), enemy = Enemy("Training Slime", 100, 100, 12, 0, 1, 1, "Slime Core"))
        val result = BattleEngine.act(state, PlayerAction.EVADE) { 0.99 }
        assertEquals(100, result.hero.hp)
        assertTrue(result.battleLog.any { it.contains("EVADE!") })
        assertEquals(3, result.evadeCooldown)
    }

    @Test fun bossCycleIntroducesFrostAndStormLoot() {
        val state = GameState(hero = Hero(totalVictories = 3), battleOver = true, victory = true, bossesDefeated = 1)
        val frost = BattleEngine.challengeBoss(state)
        assertTrue(frost.enemy.name.contains("Frost Colossus"))
        assertEquals("Frost Core", frost.enemy.drop)
        val storm = BattleEngine.challengeBoss(state.copy(bossesDefeated = 2))
        assertTrue(storm.enemy.name.contains("Storm Drake"))
        assertEquals("Storm Scale", storm.enemy.drop)
    }

}

class V070CombatAndCraftingTest {
    @org.junit.Test fun criticalChanceIsConfigurableAndDeterministicallyTestable() {
        val state = GameState(hero = Hero(attack = 18), enemy = Enemy("Training Slime", 100, 100, 1, 2, 1, 1, "Slime Core"), criticalChance = 0.5, dodgeChance = 0.0)
        val crit = BattleEngine.act(state, PlayerAction.ATTACK) { 0.0 }
        org.junit.Assert.assertTrue(crit.battleLog.any { it.contains("CRITICAL!") })
        val noCrit = BattleEngine.act(state.copy(criticalChance = 0.0), PlayerAction.ATTACK) { 0.0 }
        org.junit.Assert.assertFalse(noCrit.battleLog.any { it.contains("CRITICAL!") })
    }

    @org.junit.Test fun randomDodgeUsesConfiguredChance() {
        val state = GameState(hero = Hero(hp = 100, maxHp = 100, defense = 0), enemy = Enemy("Training Slime", 100, 100, 12, 0, 1, 1, "Slime Core"), criticalChance = 0.0, dodgeChance = 0.5)
        val dodged = BattleEngine.act(state, PlayerAction.DEFEND) { 0.0 }
        org.junit.Assert.assertEquals(100, dodged.hero.hp)
        org.junit.Assert.assertTrue(dodged.battleLog.any { it.contains("DODGE!") })
    }

    @org.junit.Test fun stormcallerRecipeConsumesMaterialsAndAddsEquipmentBonus() {
        val state = GameState(hero = Hero(gold = 100), inventory = mapOf("Storm Scale" to 2, "Storm Essence" to 2))
        val crafted = BattleEngine.craftStormcallerEdge(state)
        org.junit.Assert.assertEquals("Stormcaller Edge", crafted.hero.weapon)
        org.junit.Assert.assertEquals(25, crafted.hero.attack)
        org.junit.Assert.assertEquals(40, crafted.hero.gold)
        org.junit.Assert.assertEquals(0, crafted.inventory["Storm Scale"])
    }

    @org.junit.Test fun probabilitiesAreClampedToSafeRanges() {
        val state = BattleEngine.setCriticalChance(BattleEngine.setDodgeChance(GameState(), 0.9), -1.0)
        org.junit.Assert.assertEquals(0.0, state.criticalChance, 0.0)
        org.junit.Assert.assertEquals(0.4, state.dodgeChance, 0.0)
    }
}


class V080ProgressionTest {
    @Test fun weaponUpgradeConsumesMaterialAndGold() {
        val state = GameState(hero = Hero(gold = 100, attack = 20), inventory = mapOf("Slime Core" to 1))
        val result = BattleEngine.upgradeWeapon(state)
        assertEquals(22, result.hero.attack)
        assertEquals(0, result.inventory["Slime Core"])
        assertEquals(60, result.hero.gold)
        assertEquals(1, result.hero.weaponUpgradeLevel)
    }

    @Test fun armorUpgradeRequiresMaterialAndImprovesDefense() {
        val state = GameState(hero = Hero(gold = 100, defense = 5), inventory = mapOf("Goblin Ear" to 1))
        val result = BattleEngine.upgradeArmor(state)
        assertEquals(6, result.hero.defense)
        assertEquals(65, result.hero.gold)
        assertEquals(1, result.hero.armorUpgradeLevel)
    }

    @Test fun storyEncounterMustFinishAndAdvancesChapterOnlyOnVictory() {
        val first = BattleEngine.challengeStoryEncounter(GameState(battleOver = true, victory = true))
        assertTrue(first.enemy.name.startsWith("Story:"))
        assertEquals(0, first.storyChapter)
        val win = BattleEngine.act(first.copy(enemy = first.enemy.copy(hp = 1, defense = 0)), PlayerAction.ATTACK) { 0.99 }
        assertEquals(1, win.storyChapter)
        val second = BattleEngine.challengeStoryEncounter(win)
        assertTrue(second.enemy.name.contains("Gate Warden Elite"))
    }

    @Test fun enemiesHaveFamilySpecificRareLootAndLootCanDrop() {
        val enemy = BattleEngine.nextEnemy(1).copy(hp = 1, maxHp = 1, defense = 0, bonusDrop = "Ancient Rune", bonusDropChance = 1.0)
        val state = GameState(enemy = enemy)
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertEquals(1, result.inventory["Ancient Rune"])
    }
}


class V090EquipmentAndBalanceTest {
    @org.junit.Test fun equippingOwnedWeaponsReplacesRatherThanStacksBonuses() {
        val base = GameState(hero = Hero(attack = 18, weapon = "Traveler's Blade"), craftedItems = listOf("Flamebrand", "Starforged Blade"))
        val flame = BattleEngine.equipOwnedWeapon(base, "Flamebrand")
        org.junit.Assert.assertEquals(23, flame.hero.attack)
        val starforged = BattleEngine.equipOwnedWeapon(flame, "Starforged Blade")
        org.junit.Assert.assertEquals(26, starforged.hero.attack)
        val back = BattleEngine.equipOwnedWeapon(starforged, "Flamebrand")
        org.junit.Assert.assertEquals(23, back.hero.attack)
    }

    @org.junit.Test fun equippingOwnedArmorReplacesBonusAndPreservesOtherDefense() {
        val base = GameState(hero = Hero(defense = 8, armor = "Worn Leather"), craftedItems = listOf("Emberguard Armor", "Windrunner Mantle"))
        val ember = BattleEngine.equipOwnedArmor(base, "Emberguard Armor")
        org.junit.Assert.assertEquals(13, ember.hero.defense)
        val wind = BattleEngine.equipOwnedArmor(ember, "Windrunner Mantle")
        org.junit.Assert.assertEquals(10, wind.hero.defense)
        val back = BattleEngine.equipOwnedArmor(wind, "Emberguard Armor")
        org.junit.Assert.assertEquals(13, back.hero.defense)
    }

    @org.junit.Test fun cannotEquipUnownedEquipment() {
        val state = GameState(hero = Hero(attack = 18))
        val result = BattleEngine.equipOwnedWeapon(state, "Stormcaller Edge")
        org.junit.Assert.assertEquals("Traveler's Blade", result.hero.weapon)
        org.junit.Assert.assertTrue(result.battleLog.last().contains("do not own"))
    }

    @org.junit.Test fun craftingReplacementArmorDoesNotStackOldArmorBonus() {
        val state = GameState(hero = Hero(gold = 100, defense = 10, armor = "Windrunner Mantle"), inventory = mapOf("Goblin Ear" to 2, "Obsidian Shard" to 2), craftedItems = listOf("Windrunner Mantle"))
        val result = BattleEngine.craftArmor(state)
        org.junit.Assert.assertEquals(13, result.hero.defense) // 10 - 2 + 5
        org.junit.Assert.assertEquals("Emberguard Armor", result.hero.armor)
    }
}
