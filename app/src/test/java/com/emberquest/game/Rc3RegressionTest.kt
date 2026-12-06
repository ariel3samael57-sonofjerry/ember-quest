package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test
import kotlin.random.Random

/** rc3 regressions: lenient quest-progress gating, Citadel boss tuning, gear tempering. */
class Rc3RegressionTest {

    private fun winBattle(state: GameState): GameState =
        BattleEngine.act(state.copy(enemy = Enemy("Moss Slime", 1, 36, 1, 0, 12, 18, "Slime Core"), battleOver = false, victory = false), PlayerAction.ATTACK) { 0.99 }

    private fun quest(state: GameState, id: String) = state.quests.first { it.id == id }

    @Test fun slimeHunterProgressCountsBeforeFirstBloodClaim() {
        val quests = defaultQuests().map { if (it.id == "first_blood") it.copy(progress = 1, claimed = false) else it }
        var state = GameState(hero = Hero(attack = 50), quests = quests)
        state = winBattle(state)
        assertEquals(1, quest(state, "slime_hunter").progress)
        // Claiming stays gated until the prerequisite is claimed.
        val full = state.copy(quests = state.quests.map { if (it.id == "slime_hunter") it.copy(progress = 3) else it })
        assertFalse(quest(BattleEngine.claimQuest(full, "slime_hunter"), "slime_hunter").claimed)
        val fbClaimed = BattleEngine.claimQuest(full, "first_blood")
        assertTrue(quest(BattleEngine.claimQuest(fbClaimed, "slime_hunter"), "slime_hunter").claimed)
    }

    @Test fun slimeHunterProgressStillCountsAfterFirstBloodClaimed() {
        val quests = defaultQuests().map { if (it.id == "first_blood") it.copy(progress = 1, claimed = true) else it }
        val state = winBattle(GameState(hero = Hero(attack = 50), quests = quests))
        assertEquals(1, quest(state, "slime_hunter").progress)
    }

    @Test fun branchQuestCountsOncePrerequisiteCompleteUnclaimed() {
        val quests = defaultQuests().map {
            when (it.id) {
                "first_blood" -> it.copy(progress = 1, claimed = true)
                "slime_hunter" -> it.copy(progress = 3, claimed = false)
                else -> it
            }
        }
        val state = winBattle(GameState(hero = Hero(attack = 50), quests = quests, selectedBranch = "crystal"))
        assertEquals(1, quest(state, "cave_path").progress)
        assertEquals(0, quest(state, "ridge_path").progress)
    }

    @Test fun questProgressDoesNotCountBeforePrerequisiteComplete() {
        val state = winBattle(GameState(hero = Hero(attack = 50)))
        assertEquals(1, quest(state, "first_blood").progress)
        // first_blood completes on this very victory; dependent progress starts next victory.
        assertEquals(0, quest(state, "slime_hunter").progress)
        val second = winBattle(state.copy(battleOver = false))
        assertEquals(1, quest(second, "slime_hunter").progress)
    }

    @Test fun citadelGuardianStatsMatchTunedScaling() {
        val hero = Hero(level = 12, totalVictories = 20)
        val boss = BattleEngine.challengeBoss(GameState(hero = hero, currentArea = "citadel", battleOver = true, victory = true)).enemy
        // level = 12 + 7 (citadel scale) = 19: HP 110+15*19, ATK 12+11*19/4, DEF 3+3*19/4
        assertEquals(395, boss.maxHp)
        assertEquals(64, boss.attack)
        assertEquals(17, boss.defense)
        assertTrue(boss.isBoss)
    }

    @Test fun bossesDefeatedRotatesKindButDoesNotInflateStats() {
        val hero = Hero(level = 12, totalVictories = 20)
        fun bossAt(bd: Int) = BattleEngine.challengeBoss(
            GameState(hero = hero, currentArea = "citadel", battleOver = true, victory = true, bossesDefeated = bd)).enemy
        val guardian0 = bossAt(0); val guardian3 = bossAt(3); val guardian6 = bossAt(6)
        assertEquals(guardian0.maxHp, guardian3.maxHp)
        assertEquals(guardian0.attack, guardian6.attack)
        assertEquals(guardian0.defense, guardian6.defense)
        assertTrue(bossAt(1).name.contains("Frost"))
        assertTrue(bossAt(2).name.contains("Storm"))
    }

    @Test fun citadelBossWinRateAtArrivalLevelInTargetBand() {
        fun policy(s: GameState): PlayerAction {
            val h = s.hero
            if (h.potions > 0 && h.hp <= h.maxHp * 0.35) return PlayerAction.POTION
            if (s.quickStrikeCooldown <= 1) return PlayerAction.QUICK_STRIKE
            if (s.fireburstCooldown <= 1) return PlayerAction.FIREBURST
            if (s.evadeCooldown <= 1 && h.hp <= h.maxHp * 0.5) return PlayerAction.EVADE
            return PlayerAction.ATTACK
        }
        var wins = 0
        for (t in 0 until 20) {
            val rng = Random(1000L + t * 17 + 12)
            val hero = Hero(level = 12, hp = 295, maxHp = 295, attack = 59, defense = 21, potions = 3, totalVictories = 20)
            var s = BattleEngine.challengeBoss(GameState(hero = hero, currentArea = "citadel", battleOver = true, victory = true, tutorialSeen = true))
            var turns = 0
            while (!s.battleOver && turns < 200) { s = BattleEngine.act(s, policy(s)) { rng.nextDouble() }; turns++ }
            if (s.victory) wins++
        }
        // rc2 was 2/20; rc3 target band is 50-65% (10-13), assert with small tolerance.
        assertTrue("citadel L12 wins=$wins/20", wins in 10..15)
    }

    @Test fun temperingCostsEscalateAndStatsIncrease() {
        assertEquals(150, BattleEngine.temperCost(0))
        assertEquals(600, BattleEngine.temperCost(1))
        assertEquals(1350, BattleEngine.temperCost(2))
        var state = GameState(hero = Hero(gold = 5000, attack = 18, defense = 5))
        state = BattleEngine.temperWeapon(state)
        assertEquals(4850, state.hero.gold)
        assertEquals(19, state.hero.attack)
        assertEquals(1, state.hero.weaponTemperLevel)
        state = BattleEngine.temperWeapon(state)
        assertEquals(4250, state.hero.gold)
        assertEquals(20, state.hero.attack)
        state = BattleEngine.temperArmor(state)
        assertEquals(4100, state.hero.gold)
        assertEquals(6, state.hero.defense)
        assertEquals(1, state.hero.armorTemperLevel)
    }

    @Test fun temperingBlockedWithoutGold() {
        val state = GameState(hero = Hero(gold = 100, attack = 18, defense = 5))
        val afterWeapon = BattleEngine.temperWeapon(state)
        assertEquals(100, afterWeapon.hero.gold)
        assertEquals(18, afterWeapon.hero.attack)
        assertEquals(0, afterWeapon.hero.weaponTemperLevel)
        val afterArmor = BattleEngine.temperArmor(state)
        assertEquals(5, afterArmor.hero.defense)
        assertEquals(0, afterArmor.hero.armorTemperLevel)
    }

    @Test fun temperLevelsSurviveSaveRoundTripAndLegacySavesDecode() {
        val state = GameState(hero = Hero(gold = 9000, weaponTemperLevel = 3, armorTemperLevel = 2, attack = 30, defense = 12))
        val decoded = SaveCodec.decode(SaveCodec.encode(state))!!
        assertEquals(3, decoded.hero.weaponTemperLevel)
        assertEquals(2, decoded.hero.armorTemperLevel)
        // rc2 saves have no temper keys: they must decode with temper levels 0.
        val legacy = SaveCodec.encode(GameState()).replace(Regex(",\"weaponTemperLevel\":0"), "").replace(Regex(",\"armorTemperLevel\":0"), "")
        val legacyDecoded = SaveCodec.decode(legacy)!!
        assertEquals(0, legacyDecoded.hero.weaponTemperLevel)
        assertEquals(0, legacyDecoded.hero.armorTemperLevel)
    }
}
