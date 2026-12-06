package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test

/** Regression tests for the Phase 1 fixes (2026-12-05 status doc findings #1-7). */
class Phase1RegressionTest {

    @Test fun blockedAbilityAttemptConsumesNoTurnAndDoesNotTickCooldown() {
        val state = GameState(quickStrikeCooldown = 2, fireburstCooldown = 3, evadeCooldown = 3)
        val once = BattleEngine.act(state, PlayerAction.QUICK_STRIKE) { 0.99 }
        assertEquals(2, once.quickStrikeCooldown)
        assertEquals(3, once.fireburstCooldown)
        assertEquals(3, once.evadeCooldown)
        assertEquals(state.hero.hp, once.hero.hp)
        assertEquals(state.enemy.hp, once.enemy.hp)
        assertEquals(state.playerActionCount, once.playerActionCount)
        assertEquals(state.enemyTurnCount, once.enemyTurnCount)
        assertFalse(once.battleOver)
        // Repeated taps cannot wear the cooldown down for free.
        val thrice = (1..3).fold(once) { s, _ -> BattleEngine.act(s, PlayerAction.QUICK_STRIKE) { 0.99 } }
        assertEquals(2, thrice.quickStrikeCooldown)
        assertEquals(state.hero.hp, thrice.hero.hp)
    }

    @Test fun completedActionStillTicksCooldowns() {
        val state = GameState(quickStrikeCooldown = 2, enemy = Enemy("Training Slime", 100, 100, 1, 2, 1, 1, "Slime Core"))
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertEquals(1, result.quickStrikeCooldown)
        // Cooldown 1 means the ability is usable again.
        val usable = BattleEngine.act(result, PlayerAction.QUICK_STRIKE) { 0.99 }
        assertEquals(2, usable.quickStrikeCooldown)
        assertTrue(usable.enemy.hp < result.enemy.hp)
    }

    @Test fun storyGateProgressCountsBeforeBeaconClaimAndStaysClaimable() {
        val quests = defaultQuests().map { q ->
            when (q.id) {
                "story_beacon" -> q.copy(progress = 1, claimed = false)
                else -> q
            }
        }
        val state = GameState(
            hero = Hero(attack = 50),
            enemy = Enemy("Story: Gate Warden Elite", 1, 100, 1, 0, 10, 10, "Warden Plate"),
            quests = quests,
            storyChapter = 1
        )
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertTrue(result.victory)
        val gate = result.quests.first { it.id == "story_gate" }
        assertEquals(1, gate.progress)
        // Claiming the gate is still gated on claiming the beacon first.
        val earlyClaim = BattleEngine.claimQuest(result, "story_gate")
        assertFalse(earlyClaim.quests.first { it.id == "story_gate" }.claimed)
        val beaconClaimed = BattleEngine.claimQuest(result, "story_beacon")
        assertTrue(beaconClaimed.quests.first { it.id == "story_beacon" }.claimed)
        val gateClaimed = BattleEngine.claimQuest(beaconClaimed, "story_gate")
        assertTrue(gateClaimed.quests.first { it.id == "story_gate" }.claimed)
        assertEquals(beaconClaimed.hero.gold + 100, gateClaimed.hero.gold)
    }

    @Test fun validatorClampsProgressAgainstCoercedGoal() {
        val overProgress = GameState(quests = listOf(defaultQuests().first().copy(goal = 0, progress = 999)))
        val safeOver = GameStateValidator.sanitize(overProgress).quests.first { it.id == "first_blood" }
        assertEquals(1, safeOver.goal)
        assertEquals(1, safeOver.progress)
        val zeroProgress = GameState(quests = listOf(defaultQuests().first().copy(goal = 0, progress = 0)))
        val safeZero = GameStateValidator.sanitize(zeroProgress).quests.first { it.id == "first_blood" }
        assertEquals(1, safeZero.goal)
        assertEquals(0, safeZero.progress)
    }

    @Test fun negativeMaxHpSanitizesInsteadOfThrowing() {
        // SaveStore.load now defers hp/maxHp clamping to the validator; a save with
        // maxHp < 0 must sanitize, not throw inside coerceIn and be discarded as corrupt.
        val safe = GameStateValidator.sanitize(GameState(hero = Hero(hp = 50, maxHp = -5)))
        assertEquals(1, safe.hero.maxHp)
        assertEquals(1, safe.hero.hp)
        val negativeHp = GameStateValidator.sanitize(GameState(hero = Hero(hp = -3, maxHp = 100)))
        assertEquals(0, negativeHp.hero.hp)
        assertEquals(100, negativeHp.hero.maxHp)
    }

    @Test fun dodgedBossNovaAppliesNoStatusEffect() {
        val frostBoss = Enemy("Ashen Glade Frost Colossus", 200, 200, 20, 0, 10, 10, "Frost Core", isBoss = true)
        val state = GameState(hero = Hero(hp = 100, maxHp = 100, defense = 0), enemy = frostBoss, enemyTurnCount = 2)
        val dodged = BattleEngine.act(state, PlayerAction.EVADE) { 0.99 }
        assertEquals(100, dodged.hero.hp)
        assertEquals(0, dodged.heroChillTurns)
        assertFalse(dodged.battleLog.any { it.contains("chills you") })
        // The same nova landing applies the status.
        val hit = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertTrue(hit.hero.hp < 100)
        assertEquals(2, hit.heroChillTurns)
    }

    @Test fun frostwardCharmSuppressesShockMessageWhenReducedToZero() {
        val stormBoss = Enemy("Ashen Glade Storm Drake", 200, 200, 20, 0, 10, 10, "Storm Scale", isBoss = true)
        val state = GameState(hero = Hero(hp = 100, maxHp = 100, defense = 0, armor = "Frostward Charm"), enemy = stormBoss, enemyTurnCount = 2)
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertEquals(0, result.heroShockTurns)
        assertFalse(result.battleLog.any { it.contains("shocks you") })
        assertTrue(result.battleLog.any { it.contains("shrugs off the shock") })
    }

    @Test fun burnMessageReportsActualDamageDealt() {
        val state = GameState(
            hero = Hero(flameRank = 0),
            enemy = Enemy("Training Slime", 2, 100, 1, 2, 1, 1, "Slime Core"),
            enemyBurnTurns = 2
        )
        val result = BattleEngine.act(state, PlayerAction.DEFEND) { 0.99 }
        // Burn (2) cannot drop the enemy below 1 HP, so only 1 damage is actually dealt.
        assertEquals(1, result.enemy.hp)
        assertTrue(result.battleLog.any { it.contains("Burn deals 1 damage") })
        assertFalse(result.battleLog.any { it.contains("Burn deals 2 damage") })
    }
}
