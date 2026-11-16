package com.emberquest.game

import org.junit.Assert.*
import org.junit.Test

class ReleaseMetadataTest {
    @Test fun releaseDefaultsRemainOfflineAndAccessible() {
        val state = GameStateValidator.sanitize(GameState())
        assertEquals("glade", state.currentArea)
        assertTrue(state.soundEnabled)
        assertFalse(state.tutorialSeen)
        assertEquals(0.15, state.criticalChance, 0.0)
        assertEquals(0.10, state.dodgeChance, 0.0)
    }

    @Test fun sanitizerBoundsEnemyAndCombatState() {
        val malformed = GameState(
            enemy = Enemy("  ", hp = 99, maxHp = 10, attack = -4, defense = -3,
                goldReward = -10, xpReward = -20, drop = "", bonusDropChance = Double.POSITIVE_INFINITY),
            enemyBurnTurns = -1, heroChillTurns = 999, quickStrikeCooldown = -5,
            battleLog = (1..20).map { "message-$it" }
        )
        val safe = GameStateValidator.sanitize(malformed)
        assertEquals("Unknown Foe", safe.enemy.name)
        assertEquals(10, safe.enemy.hp)
        assertEquals(0, safe.enemy.attack)
        assertEquals(0, safe.enemy.defense)
        assertEquals(0.0, safe.enemy.bonusDropChance, 0.0)
        assertEquals(0, safe.enemyBurnTurns)
        assertEquals(100, safe.heroChillTurns)
        assertEquals(0, safe.quickStrikeCooldown)
        assertEquals(8, safe.battleLog.size)
    }
}
