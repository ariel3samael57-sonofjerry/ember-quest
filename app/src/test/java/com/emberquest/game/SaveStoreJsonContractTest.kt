package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test

class SaveStoreJsonContractTest {
    @Test fun defaultStateHasExpectedStartingResourcesAndQuestChain() {
        val state = GameState()
        assertEquals(10, state.hero.gems)
        assertEquals(2, state.hero.potions)
        assertEquals(10, state.quests.size)
        assertEquals(0, state.hero.totalVictories)
        assertEquals("glade", state.currentArea)
    }

    @Test fun worldMapUnlocksRegionsByVictoryCount() {
        val locked = BattleEngine.travel(GameState(), "caves")
        assertEquals("glade", locked.currentArea)
        val unlocked = BattleEngine.travel(GameState(hero = Hero(totalVictories = 3)), "caves")
        assertEquals("caves", unlocked.currentArea)
    }

    @Test fun branchChoiceRequiresClaimedPrerequisiteAndIsPermanent() {
        val initial = GameState()
        assertEquals("", BattleEngine.chooseBranch(initial, "crystal").selectedBranch)
        val ready = initial.copy(quests = initial.quests.map { if (it.id == "slime_hunter") it.copy(claimed = true) else it })
        val chosen = BattleEngine.chooseBranch(ready, "crystal")
        assertEquals("crystal", chosen.selectedBranch)
        assertEquals("crystal", BattleEngine.chooseBranch(chosen, "ember").selectedBranch)
    }

    @Test fun craftingConsumesMaterialsAndCannotCraftSameEpicWeaponTwice() {
        val state = GameState(hero = Hero(gold = 100), inventory = mapOf("Slime Core" to 3, "Ember Fur" to 2, "Goblin Ear" to 0, "Obsidian Shard" to 0))
        val crafted = BattleEngine.craftWeapon(state)
        assertEquals("Starforged Blade", crafted.hero.weapon)
        assertEquals("Epic", crafted.hero.weaponRarity)
        assertEquals(26, crafted.hero.attack)
        assertEquals(0, crafted.inventory["Slime Core"])
        assertEquals(60, crafted.hero.gold)
        assertEquals(60, BattleEngine.craftWeapon(crafted).hero.gold)
    }
}
