package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test

/** True JSON round-trip tests for the save codec (schema v10). */
class SaveCodecRoundTripTest {

    @Test fun roundTripPreservesHeroQuestsAndProgress() {
        val state = GameState(
            hero = Hero(name = "Ash the Wanderer", level = 5, hp = 73, maxHp = 140, attack = 26, defense = 9,
                gold = 321, gems = 7, potions = 3, xp = 55, weapon = "Starforged Blade", armor = "Emberguard Armor",
                shards = 2, questsCompleted = 3, totalVictories = 9, weaponRarity = "Epic", armorRarity = "Rare",
                skillPoints = 1, powerRank = 2, vitalityRank = 1, wardRank = 1, flameRank = 0,
                weaponUpgradeLevel = 2, armorUpgradeLevel = 1),
            inventory = mapOf("Slime Core" to 4, "Ancient Rune" to 1, "Moonleaf" to 2),
            quests = defaultQuests().map { if (it.id == "slime_hunter") it.copy(progress = 3, claimed = true) else it },
            dayStamp = "2026-12-05", dailyClaimed = true, currentArea = "caves", selectedBranch = "crystal",
            craftedItems = listOf("Starforged Blade", "Emberguard Armor"), bossesDefeated = 2, storyChapter = 1,
            tutorialSeen = true, largeText = true, highContrast = false, criticalChance = 0.25, dodgeChance = 0.2,
            soundEnabled = false
        )
        val decoded = SaveCodec.decode(SaveCodec.encode(state))
        assertNotNull(decoded)
        decoded!!
        assertEquals(state.hero, decoded.hero)
        assertEquals(4, decoded.inventory["Slime Core"])
        assertEquals(1, decoded.inventory["Ancient Rune"])
        val slime = decoded.quests.first { it.id == "slime_hunter" }
        assertEquals(3, slime.progress); assertTrue(slime.claimed)
        assertEquals("caves", decoded.currentArea)
        assertEquals("crystal", decoded.selectedBranch)
        assertEquals(1, decoded.storyChapter)
        assertEquals(2, decoded.bossesDefeated)
        assertTrue(decoded.craftedItems.containsAll(listOf("Starforged Blade", "Emberguard Armor")))
        assertTrue(decoded.largeText); assertFalse(decoded.soundEnabled)
        assertEquals(0.25, decoded.criticalChance, 0.0001)
    }

    @Test fun corruptPayloadDecodesToNull() {
        assertNull(SaveCodec.decode("{not json"))
        assertNull(SaveCodec.decode("{}"))
        assertFalse(SaveCodec.hasReadableStructure("{not json"))
        assertTrue(SaveCodec.hasReadableStructure(SaveCodec.encode(GameState())))
    }

    @Test fun negativeMaxHpSaveIsSanitizedNotDiscarded() {
        val raw = SaveCodec.encode(GameState(hero = Hero(hp = 50, maxHp = 100)))
            .replace("\"maxHp\":100", "\"maxHp\":-5")
        val decoded = SaveCodec.decode(raw)
        assertNotNull("negative maxHp must sanitize, not discard the save", decoded)
        assertTrue(decoded!!.hero.maxHp >= 1)
        assertTrue(decoded.hero.hp in 0..decoded.hero.maxHp)
    }

    @Test fun legacySaveWithHeroBurnTurnsKeyStillDecodes() {
        // rc1 saves contain a heroBurnTurns key; rc2 removed the field — old saves must still load.
        val raw = SaveCodec.encode(GameState(hero = Hero(gold = 42)))
            .replace("\"enemyBurnTurns\":0", "\"enemyBurnTurns\":0,\"heroBurnTurns\":3")
        val decoded = SaveCodec.decode(raw)
        assertNotNull(decoded)
        assertEquals(42, decoded!!.hero.gold)
    }
}
