package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test

class ReleaseCandidateRegressionTest {
    @Test fun sanitizerClampsMalformedHeroAndInventoryValues() {
        val malformed = GameState(
            hero = Hero(name = "   ", level = -8, hp = 900, maxHp = 0, attack = -4, defense = -2, gold = -1, gems = -3, potions = -4),
            inventory = mapOf("Slime Core" to -99, "Moonleaf" to 2),
            criticalChance = Double.NaN,
            dodgeChance = 4.0,
            storyChapter = 99,
            currentArea = "not-a-region"
        )
        val safe = GameStateValidator.sanitize(malformed)
        assertEquals("Ash the Wanderer", safe.hero.name)
        assertEquals(1, safe.hero.level)
        assertEquals(1, safe.hero.maxHp)
        assertEquals(1, safe.hero.hp)
        assertEquals(1, safe.hero.attack)
        assertEquals(0, safe.hero.defense)
        assertEquals(0, safe.hero.gold)
        assertEquals(0, safe.inventory["Slime Core"])
        assertEquals(2, safe.inventory["Moonleaf"])
        assertEquals(0.0, safe.criticalChance, 0.0)
        assertEquals(0.4, safe.dodgeChance, 0.0)
        assertEquals(2, safe.storyChapter)
        assertEquals("glade", safe.currentArea)
    }

    @Test fun sanitizerKeepsAllCurrentQuestIdsAndBoundsProgress() {
        val state = GameState(quests = listOf(defaultQuests().first().copy(goal = 0, progress = 999)))
        val safe = GameStateValidator.sanitize(state)
        assertEquals(defaultQuests().size, safe.quests.size)
        val firstBlood = safe.quests.first { it.id == "first_blood" }
        assertEquals(1, firstBlood.goal)
        assertEquals(1, firstBlood.progress)
        assertTrue(safe.quests.any { it.id == "story_gate" })
    }

    @Test fun completedBattleDoesNotRewardTwice() {
        val state = GameState(battleOver = true, victory = true, hero = Hero(gold = 100), enemy = Enemy("Test", 0, 10, 1, 0, 50, 30, "Slime Core"))
        val result = BattleEngine.act(state, PlayerAction.ATTACK) { 0.99 }
        assertEquals(100, result.hero.gold)
        assertEquals(state.inventory, result.inventory)
    }

    @Test fun dailyRewardCannotBeClaimedTwiceOnSameDay() {
        val once = BattleEngine.claimDaily(GameState(), "2026-10-26")
        val twice = BattleEngine.claimDaily(once, "2026-10-26")
        assertEquals(20, once.hero.gold)
        assertEquals(20, twice.hero.gold)
        assertEquals(1, twice.hero.gems - GameState().hero.gems)
    }

    @Test fun unknownRegionAndLockedRegionDoNotChangeTravelState() {
        val initial = GameState()
        assertEquals("glade", BattleEngine.travel(initial, "not-a-region").currentArea)
        assertEquals("glade", BattleEngine.travel(initial, "citadel").currentArea)
    }
}
