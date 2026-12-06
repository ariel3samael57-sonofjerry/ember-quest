package com.emberquest.game

import kotlin.random.Random

object BattleEngine {
    private fun log(state: GameState, message: String) = (state.battleLog + message).takeLast(8)

    fun act(state: GameState, action: PlayerAction, roll: () -> Double = { Random.nextDouble() }): GameState {
        if (state.battleOver) return state
        var hero = state.hero
        var enemy = state.enemy
        var guarding = false
        var evading = false
        var fireburstUsed = false
        var quickCd = (state.quickStrikeCooldown - 1).coerceAtLeast(0)
        var fireCd = (state.fireburstCooldown - 1).coerceAtLeast(0)
        var evadeCd = (state.evadeCooldown - 1).coerceAtLeast(0)
        var actionCount = state.playerActionCount + 1
        val chillPenalty = if (state.heroChillTurns > 0) 0.75 else 1.0
        val shockPenalty = if (state.heroShockTurns > 0) 0.85 else 1.0
        val messages = state.battleLog.toMutableList()
        fun strike(multiplier: Double, label: String) {
            val equipmentCrit = if (hero.weapon == "Stormcaller Edge") 0.08 else 0.0
            val critical = roll() < (state.criticalChance + equipmentCrit).coerceIn(0.0, 0.75)
            val abilityBonus = when {
                label == "Quick Strike" && hero.weapon == "Starforged Blade" -> 0.25
                label == "Fireburst" && hero.weapon == "Flamebrand" -> 0.25
                else -> 0.0
            }
            val base = ((hero.attack - enemy.defense).coerceAtLeast(1) * (multiplier + abilityBonus) * chillPenalty * shockPenalty).toInt().coerceAtLeast(1)
            val damage = if (critical) (base * 1.5).toInt().coerceAtLeast(base + 1) else base
            enemy = enemy.copy(hp = (enemy.hp - damage).coerceAtLeast(0))
            messages.add("${if (critical) "CRITICAL! " else ""}$label deals $damage damage to ${enemy.name}.")
            if (critical) messages.add("Critical hit! Your configured critical chance is ${(state.criticalChance * 100).toInt()}% before equipment bonuses.")
        }
        when (action) {
            PlayerAction.ATTACK -> {
                strike(1.0, "${hero.name}'s attack")
                if (hero.flameRank > 0 && enemy.hp > 0) messages.add("Flame mastery scorches ${enemy.name}.")
            }
            PlayerAction.QUICK_STRIKE -> {
                if (state.quickStrikeCooldown > 1) return state.copy(battleLog = log(state, "Quick Strike recharges in ${state.quickStrikeCooldown - 1} turn(s)."))
                strike(1.8, "Quick Strike")
                quickCd = 2
            }
            PlayerAction.FIREBURST -> {
                if (state.fireburstCooldown > 1) return state.copy(battleLog = log(state, "Fireburst recharges in ${state.fireburstCooldown - 1} turn(s)."))
                strike(1.4, "Fireburst")
                if (enemy.hp > 0) { fireburstUsed = true; messages.add("Fireburst ignites ${enemy.name}!") }
                fireCd = 3
            }
            PlayerAction.EVADE -> {
                if (state.evadeCooldown > 1) return state.copy(battleLog = log(state, "Evasive Roll recharges in ${state.evadeCooldown - 1} turn(s)."))
                evading = true; evadeCd = 3
                messages.add("You roll clear. The next enemy strike will miss.")
            }
            PlayerAction.DEFEND -> { guarding = true; messages.add("${hero.name} raises their guard.") }
            PlayerAction.POTION -> {
                if (hero.potions <= 0 || hero.hp >= hero.maxHp) {
                    messages.add(if (hero.potions <= 0) "You're out of potions." else "Your HP is already full.")
                    return state.copy(battleLog = messages.takeLast(8))
                }
                val healed = minOf(35, hero.maxHp - hero.hp)
                hero = hero.copy(hp = hero.hp + healed, potions = hero.potions - 1)
                messages.add("Potion restores $healed HP.")
            }
        }
        if (enemy.hp <= 0) {
            hero = hero.copy(gold = hero.gold + enemy.goldReward + if (enemy.isBoss) 75 else 0, xp = hero.xp + enemy.xpReward + if (enemy.isBoss) 60 else 0,
                totalVictories = hero.totalVictories + 1, shards = hero.shards + if (enemy.name.contains("Warden")) 2 else 0)
            val inv = state.inventory.toMutableMap()
            inv[enemy.drop] = (inv[enemy.drop] ?: 0) + 1
            val bonusDropped = enemy.bonusDrop.isNotBlank() && roll() < enemy.bonusDropChance
            if (bonusDropped) {
                inv[enemy.bonusDrop] = (inv[enemy.bonusDrop] ?: 0) + 1
                messages.add("Rare loot found: ${enemy.bonusDrop}!")
            }
            if (enemy.name.startsWith("Story:")) {
                val nextChapter = (state.storyChapter + 1).coerceAtMost(2)
                messages.add("Story chapter ${nextChapter} complete!")
            }
            if (enemy.isBoss && enemy.name.contains("Frost", ignoreCase = true)) {
                inv["Frost Crystal"] = (inv["Frost Crystal"] ?: 0) + 1
                messages.add("Bonus boss drop: Frost Crystal.")
            }
            if (enemy.isBoss && enemy.name.contains("Storm", ignoreCase = true)) {
                inv["Storm Essence"] = (inv["Storm Essence"] ?: 0) + 1
                messages.add("Bonus boss drop: Storm Essence.")
            }
            if (enemy.drop == "Obsidian Shard") hero = hero.copy(shards = hero.shards + 1)
            val qs = state.quests.map { q ->
                val active = q.branch.isEmpty() || q.branch == state.selectedBranch
                if (!q.claimed && active && q.id != "supply_run" && (q.id != "boss_slayer" || enemy.isBoss) &&
                    (q.id != "elite_breaker" || enemy.isBoss || enemy.name.contains("Elite")) &&
                    (q.id != "story_beacon" || enemy.name.contains("Story: Beacon")) &&
                    (q.id != "story_gate" || enemy.name.contains("Story: Gate")) &&
                    (q.id != "relic_hunter" || (enemy.bonusDrop == "Ancient Rune" && bonusDropped)) &&
                    // Progress counts once the prerequisite quest is COMPLETE (progress >= goal),
                    // even before its reward is claimed; claiming a quest still requires claiming
                    // its prerequisite first (see claimQuest). Applies to story and normal quests.
                    (q.prerequisite.isEmpty() || state.quests.any { it.id == q.prerequisite && (it.claimed || it.progress >= it.goal) }))
                    q.copy(progress = (q.progress + 1).coerceAtMost(q.goal)) else q
            }
            messages.add("${enemy.name} defeated! +${enemy.goldReward + if (enemy.isBoss) 75 else 0} Gold, +${enemy.xpReward + if (enemy.isBoss) 60 else 0} XP, found ${enemy.drop}.")
            var leveled = hero
            while (leveled.xp >= leveled.level * 40) {
                val threshold = leveled.level * 40
                leveled = leveled.copy(level = leveled.level + 1, xp = leveled.xp - threshold,
                    maxHp = leveled.maxHp + 15, hp = leveled.maxHp + 15, attack = leveled.attack + 3, defense = leveled.defense + 1, skillPoints = leveled.skillPoints + 1)
                messages.add("LEVEL UP! Level ${leveled.level} — your stats increased.")
            }
            return state.copy(hero = leveled, enemy = enemy, inventory = inv, quests = qs, bossesDefeated = state.bossesDefeated + if (enemy.isBoss) 1 else 0, storyChapter = if (enemy.name.startsWith("Story:")) (state.storyChapter + 1).coerceAtMost(2) else state.storyChapter,
                enemyBurnTurns = 0, enemyTurnCount = 0, battleLog = messages.takeLast(8), battleOver = true, victory = true, defending = false,
                quickStrikeCooldown = quickCd, fireburstCooldown = fireCd, evadeCooldown = evadeCd, evading = false, playerActionCount = actionCount)
        }
        var burnTurns = state.enemyBurnTurns
        if ((hero.flameRank > 0 && action == PlayerAction.ATTACK || fireburstUsed) && enemy.hp > 0) burnTurns = maxOf(burnTurns, if (fireburstUsed) 4 else 3)
        if (burnTurns > 0 && enemy.hp > 0) {
            val burn = 2 + hero.flameRank * 2
            // Status ticks cannot bypass the normal victory/reward pipeline; leave at least 1 HP.
            val hpAfterBurn = (enemy.hp - burn).coerceAtLeast(1)
            val dealt = enemy.hp - hpAfterBurn
            enemy = enemy.copy(hp = hpAfterBurn)
            burnTurns -= 1
            if (dealt > 0) messages.add("Burn deals $dealt damage to ${enemy.name}.")
        }
        val turnCount = state.enemyTurnCount + 1
        val bossNova = enemy.isBoss && turnCount % 3 == 0
        val raw = (enemy.attack - hero.defense).coerceAtLeast(1)
        val baseDamage = if (guarding) (raw / 2).coerceAtLeast(1) else raw
        val damage = if (bossNova) (if (guarding) (baseDamage * 1.4).toInt() else baseDamage * 2).coerceAtLeast(1) else baseDamage
        val dodgeBonus = if (hero.armor == "Windrunner Mantle") 0.12 else 0.0
        val randomDodge = roll() < (state.dodgeChance + dodgeBonus).coerceIn(0.0, 0.75)
        val dodged = state.evading || evading || randomDodge
        if (dodged) {
            messages.add(if (state.evading || evading) "EVADE! You avoid the incoming strike." else "DODGE! Your agility avoids the strike.")
        } else {
            hero = hero.copy(hp = (hero.hp - damage).coerceAtLeast(0))
            messages.add(if (bossNova) "${enemy.name} unleashes ${bossMoveName(enemy)} for $damage damage!" else "${enemy.name} hits for $damage damage.")
        }
        val consumesDebuffTurn = action == PlayerAction.ATTACK || action == PlayerAction.QUICK_STRIKE || action == PlayerAction.FIREBURST
        var chillTurns = if (consumesDebuffTurn) (state.heroChillTurns - 1).coerceAtLeast(0) else state.heroChillTurns
        var shockTurns = if (consumesDebuffTurn) (state.heroShockTurns - 1).coerceAtLeast(0) else state.heroShockTurns
        // Nova status effects only land when the nova itself hits.
        if (bossNova && !dodged && enemy.name.contains("Frost", ignoreCase = true) && hero.hp > 0) {
            chillTurns = if (hero.armor == "Frostward Charm") 1 else 2
            messages.add("FROSTFALL chills you: your next ${if (chillTurns == 1) "attack deals" else "two attacks deal"} 25% less damage.")
        }
        if (bossNova && !dodged && enemy.name.contains("Storm", ignoreCase = true) && hero.hp > 0) {
            shockTurns = if (hero.armor == "Frostward Charm") 0 else 1
            if (shockTurns > 0) messages.add("STORMBREAK shocks you: your next attack deals 15% less damage.")
            else messages.add("Your Frostward Charm shrugs off the shock.")
        }
        if (enemy.isBoss && turnCount % 4 == 0 && hero.hp > 0 && !(state.evading || evading || randomDodge)) {
            hero = hero.copy(hp = (hero.hp - 3).coerceAtLeast(0))
            messages.add("Lingering embers deal 3 additional damage.")
        }
        if (hero.hp <= 0) {
            messages.add("You fell in battle. Rest to recover; your currency is safe.")
            return state.copy(hero = hero, enemy = enemy, enemyBurnTurns = burnTurns, enemyTurnCount = turnCount, battleLog = messages.takeLast(8), battleOver = true, victory = false, defending = false,
                quickStrikeCooldown = quickCd, fireburstCooldown = fireCd, evadeCooldown = evadeCd, evading = false, playerActionCount = actionCount, heroChillTurns = chillTurns, heroShockTurns = shockTurns)
        }
        return state.copy(hero = hero, enemy = enemy, enemyBurnTurns = burnTurns, enemyTurnCount = turnCount, battleLog = messages.takeLast(8), defending = false,
            quickStrikeCooldown = quickCd, fireburstCooldown = fireCd, evadeCooldown = evadeCd, evading = false, playerActionCount = actionCount, heroChillTurns = chillTurns, heroShockTurns = shockTurns)
    }

    private fun bossMoveName(enemy: Enemy): String = when {
        enemy.name.contains("Frost") -> "FROSTFALL"
        enemy.name.contains("Storm") -> "STORMBREAK"
        else -> "CINDER NOVA"
    }

    fun nextEnemy(level: Int, areaId: String = "glade"): Enemy {
        val area = WorldMap.areas.firstOrNull { it.id == areaId } ?: WorldMap.areas.first()
        val cycle = (level - 1) % 4
        val base = when (cycle) {
            0 -> Triple("Moss Slime", "Slime Core", 28)
            1 -> Triple("Cave Goblin", "Goblin Ear", 34)
            2 -> Triple("Ember Wolf", "Ember Fur", 39)
            else -> Triple("Obsidian Warden", "Obsidian Shard", 48)
        }
        val scale = level + area.enemyScale
        val hp = base.third + scale * 8
        val prefix = if (area.id == "glade") "" else "${area.name.substringBefore(' ')} "
        val bonus = when (cycle) {
            0 -> "Moonleaf" to 0.18
            1 -> "Ancient Rune" to 0.10
            2 -> "Ancient Rune" to 0.14
            else -> "Warden Plate" to 0.16
        }
        return Enemy(prefix + base.first, hp, hp, 6 + scale * 2, 1 + scale / 2,
            12 + scale * 3, 16 + scale * 5, base.second, bonusDrop = bonus.first, bonusDropChance = bonus.second)
    }

    fun startNext(state: GameState): GameState {
        val hero = if (!state.victory) state.hero.copy(hp = state.hero.maxHp) else state.hero
        return GameState(hero = hero, enemy = nextEnemy(hero.level, state.currentArea),
            battleLog = listOf(if (state.victory) "A new foe approaches!" else "You rest at camp and recover HP."),
            inventory = state.inventory, quests = state.quests, dayStamp = state.dayStamp, dailyClaimed = state.dailyClaimed,
            currentArea = state.currentArea, selectedBranch = state.selectedBranch, craftedItems = state.craftedItems,
            bossesDefeated = state.bossesDefeated, storyChapter = state.storyChapter, tutorialSeen = state.tutorialSeen, largeText = state.largeText, highContrast = state.highContrast,
            enemyBurnTurns = 0, enemyTurnCount = 0, soundEnabled = state.soundEnabled,
            quickStrikeCooldown = 0, fireburstCooldown = 0, evadeCooldown = 0, evading = false, playerActionCount = 0, criticalChance = state.criticalChance, dodgeChance = state.dodgeChance, heroChillTurns = 0, heroShockTurns = 0)
    }

    fun challengeBoss(state: GameState): GameState {
        if (state.hero.totalVictories < 3) return state.copy(battleLog = log(state, "Defeat 3 foes before challenging a regional boss."))
        if (!state.battleOver) return state.copy(battleLog = log(state, "Finish the current encounter before challenging a boss."))
        val area = WorldMap.areas.firstOrNull { it.id == state.currentArea } ?: WorldMap.areas.first()
        // Boss scaling tuned in rc3: attack/HP/defense growth softened and bossesDefeated
        // no longer inflates boss level (it only rotates boss kind) — repeat bosses used
        // to outscale hero growth and wall off the Citadel.
        val level = state.hero.level + area.enemyScale
        val bossKind = state.bossesDefeated % 3
        val boss = when (bossKind) {
            1 -> Enemy("${area.name} Frost Colossus", 125 + level * 12, 125 + level * 12, 10 + level * 11 / 4, 4 + level * 3 / 4,
                85 + level * 8, 65 + level * 8, "Frost Core", isBoss = true)
            2 -> Enemy("${area.name} Storm Drake", 115 + level * 13, 115 + level * 13, 12 + level * 11 / 4, 2 + level * 3 / 4,
                95 + level * 8, 70 + level * 8, "Storm Scale", isBoss = true)
            else -> Enemy("${area.name} Guardian", 110 + level * 15, 110 + level * 15, 12 + level * 11 / 4,
                3 + level * 3 / 4, 70 + level * 8, 55 + level * 8, "Obsidian Shard", isBoss = true)
        }
        return state.copy(enemy = boss, battleOver = false, victory = false, defending = false, enemyBurnTurns = 0, enemyTurnCount = 0,
            battleLog = listOf("BOSS CHALLENGE: ${boss.name} emerges! Signature move: ${bossMoveName(boss)} every third enemy turn."),
            quickStrikeCooldown = 0, fireburstCooldown = 0, evadeCooldown = 0, evading = false, playerActionCount = 0, criticalChance = state.criticalChance, dodgeChance = state.dodgeChance, heroChillTurns = 0, heroShockTurns = 0)
    }

    fun challengeStoryEncounter(state: GameState): GameState {
        if (!state.battleOver) return state.copy(battleLog = log(state, "Finish the current encounter before entering the story encounter."))
        if (state.storyChapter >= 2) return state.copy(battleLog = log(state, "The current story arc is complete. More chapters are coming."))
        val chapter = state.storyChapter
        val level = state.hero.level + (WorldMap.areas.firstOrNull { it.id == state.currentArea }?.enemyScale ?: 0)
        val enemy = if (chapter == 0) Enemy("Story: Beacon Sentinel", 70 + level * 12, 70 + level * 12, 8 + level * 2, 2 + level / 2, 45 + level * 4, 40 + level * 5, "Ancient Rune", bonusDrop = "Moonleaf", bonusDropChance = 0.35)
            else Enemy("Story: Gate Warden Elite", 95 + level * 14, 95 + level * 14, 10 + level * 2, 3 + level / 2, 65 + level * 5, 55 + level * 6, "Warden Plate", isBoss = false, bonusDrop = "Ancient Rune", bonusDropChance = 0.45)
        return state.copy(enemy = enemy, battleOver = false, victory = false, defending = false, enemyBurnTurns = 0, enemyTurnCount = 0,
            quickStrikeCooldown = 0, fireburstCooldown = 0, evadeCooldown = 0, evading = false, playerActionCount = 0, heroChillTurns = 0, heroShockTurns = 0,
            battleLog = listOf(if (chapter == 0) "STORY: A broken beacon pulses beneath the ruins. Defeat its Sentinel." else "STORY: The sealed gate stirs. Defeat the Elite Warden."))
    }

    fun upgradeWeapon(state: GameState): GameState {
        val h = state.hero; val level = h.weaponUpgradeLevel
        if (level >= 3) return state.copy(battleLog = log(state, "Weapon is already at maximum upgrade level."))
        val cost = 40 + level * 35
        val material = if (level == 0) "Slime Core" else if (level == 1) "Ancient Rune" else "Warden Plate"
        if (h.gold < cost || (state.inventory[material] ?: 0) < 1) return state.copy(battleLog = log(state, "Weapon upgrade needs $cost Gold and 1 $material."))
        val inv = state.inventory.toMutableMap(); inv[material] = inv.getValue(material) - 1
        val updated = h.copy(gold = h.gold - cost, attack = h.attack + 2, weaponUpgradeLevel = level + 1)
        return state.copy(hero = updated, inventory = inv, battleLog = log(state, "${h.weapon} upgraded to +${level + 1}! ATK +2."))
    }

    fun upgradeArmor(state: GameState): GameState {
        val h = state.hero; val level = h.armorUpgradeLevel
        if (level >= 3) return state.copy(battleLog = log(state, "Armor is already at maximum upgrade level."))
        val cost = 35 + level * 30
        val material = if (level == 0) "Goblin Ear" else if (level == 1) "Warden Plate" else "Ancient Rune"
        if (h.gold < cost || (state.inventory[material] ?: 0) < 1) return state.copy(battleLog = log(state, "Armor upgrade needs $cost Gold and 1 $material."))
        val inv = state.inventory.toMutableMap(); inv[material] = inv.getValue(material) - 1
        val updated = h.copy(gold = h.gold - cost, defense = h.defense + 1, armorUpgradeLevel = level + 1)
        return state.copy(hero = updated, inventory = inv, battleLog = log(state, "${h.armor} upgraded to +${level + 1}! DEF +1."))
    }

    // Tempering: repeatable late-game gold sink. Each temper adds +1 ATK (weapon) or
    // +1 DEF (armor) at a quadratically escalating gold cost; no material required.
    fun temperCost(temperLevel: Int): Int = 150 * (temperLevel + 1) * (temperLevel + 1)

    fun temperWeapon(state: GameState): GameState {
        val h = state.hero; val cost = temperCost(h.weaponTemperLevel)
        if (h.gold < cost) return state.copy(battleLog = log(state, "Weapon tempering needs $cost Gold."))
        val updated = h.copy(gold = h.gold - cost, attack = h.attack + 1, weaponTemperLevel = h.weaponTemperLevel + 1)
        return state.copy(hero = updated, battleLog = log(state, "${h.weapon} tempered to +${h.weaponTemperLevel + 1}! ATK +1."))
    }

    fun temperArmor(state: GameState): GameState {
        val h = state.hero; val cost = temperCost(h.armorTemperLevel)
        if (h.gold < cost) return state.copy(battleLog = log(state, "Armor tempering needs $cost Gold."))
        val updated = h.copy(gold = h.gold - cost, defense = h.defense + 1, armorTemperLevel = h.armorTemperLevel + 1)
        return state.copy(hero = updated, battleLog = log(state, "${h.armor} tempered to +${h.armorTemperLevel + 1}! DEF +1."))
    }

    fun setCriticalChance(state: GameState, value: Double): GameState = state.copy(criticalChance = value.coerceIn(0.0, 0.50))
    fun setDodgeChance(state: GameState, value: Double): GameState = state.copy(dodgeChance = value.coerceIn(0.0, 0.40))

    fun craftFrostwardCharm(state: GameState): GameState {
        if ("Frostward Charm" in state.craftedItems) return state.copy(battleLog = log(state, "Frostward Charm has already been crafted."))
        if ((state.inventory["Frost Core"] ?: 0) < 2 || (state.inventory["Frost Crystal"] ?: 0) < 2 || state.hero.gold < 55)
            return state.copy(battleLog = log(state, "Need 2 Frost Cores, 2 Frost Crystals, and 55 Gold."))
        val inv = state.inventory.toMutableMap(); inv["Frost Core"] = inv.getValue("Frost Core") - 2; inv["Frost Crystal"] = inv.getValue("Frost Crystal") - 2
        return state.copy(hero = state.hero.copy(gold = state.hero.gold - 55, armor = "Frostward Charm", armorRarity = "Legendary", defense = (state.hero.defense - armorBonus(state.hero.armor) + armorBonus("Frostward Charm")).coerceAtLeast(0)), inventory = inv, craftedItems = state.craftedItems + "Frostward Charm", battleLog = log(state, "Crafted Legendary Frostward Charm! DEF +3."))
    }

    fun craftStormcallerEdge(state: GameState): GameState {
        if ("Stormcaller Edge" in state.craftedItems) return state.copy(battleLog = log(state, "Stormcaller Edge has already been crafted."))
        if ((state.inventory["Storm Scale"] ?: 0) < 2 || (state.inventory["Storm Essence"] ?: 0) < 2 || state.hero.gold < 60)
            return state.copy(battleLog = log(state, "Need 2 Storm Scales, 2 Storm Essences, and 60 Gold."))
        val inv = state.inventory.toMutableMap(); inv["Storm Scale"] = inv.getValue("Storm Scale") - 2; inv["Storm Essence"] = inv.getValue("Storm Essence") - 2
        return state.copy(hero = state.hero.copy(gold = state.hero.gold - 60, weapon = "Stormcaller Edge", weaponRarity = "Legendary", attack = (state.hero.attack - weaponBonus(state.hero.weapon) + weaponBonus("Stormcaller Edge")).coerceAtLeast(1)), inventory = inv, craftedItems = state.craftedItems + "Stormcaller Edge", battleLog = log(state, "Crafted Legendary Stormcaller Edge! ATK +7 and +8% critical chance."))
    }

    fun craftWindrunnerMantle(state: GameState): GameState {
        if ("Windrunner Mantle" in state.craftedItems) return state.copy(battleLog = log(state, "Windrunner Mantle has already been crafted."))
        if ((state.inventory["Ember Fur"] ?: 0) < 3 || (state.inventory["Storm Scale"] ?: 0) < 1 || state.hero.gold < 45)
            return state.copy(battleLog = log(state, "Need 3 Ember Fur, 1 Storm Scale, and 45 Gold."))
        val inv = state.inventory.toMutableMap(); inv["Ember Fur"] = inv.getValue("Ember Fur") - 3; inv["Storm Scale"] = inv.getValue("Storm Scale") - 1
        return state.copy(hero = state.hero.copy(gold = state.hero.gold - 45, armor = "Windrunner Mantle", armorRarity = "Epic", defense = (state.hero.defense - armorBonus(state.hero.armor) + armorBonus("Windrunner Mantle")).coerceAtLeast(0)), inventory = inv, craftedItems = state.craftedItems + "Windrunner Mantle", battleLog = log(state, "Crafted Epic Windrunner Mantle! DEF +2 and +12% dodge chance."))
    }

    fun setTutorialSeen(state: GameState): GameState = state.copy(tutorialSeen = true)
    fun setLargeText(state: GameState, enabled: Boolean): GameState = state.copy(largeText = enabled)
    fun setHighContrast(state: GameState, enabled: Boolean): GameState = state.copy(highContrast = enabled)
    fun setSoundEnabled(state: GameState, enabled: Boolean): GameState = state.copy(soundEnabled = enabled)

    fun purchaseSkill(state: GameState, skill: String): GameState {
        val h = state.hero
        if (h.skillPoints <= 0) return state.copy(battleLog = log(state, "You need a skill point. Earn one each time you level up."))
        val updated = when (skill) {
            "power" -> if (h.powerRank >= 3) return state.copy(battleLog = log(state, "Power Strike is already maxed.")) else h.copy(powerRank = h.powerRank + 1, attack = h.attack + 2)
            "vitality" -> if (h.vitalityRank >= 3) return state.copy(battleLog = log(state, "Vitality is already maxed.")) else h.copy(vitalityRank = h.vitalityRank + 1, maxHp = h.maxHp + 10, hp = h.hp + 10)
            "ward" -> if (h.wardRank >= 3) return state.copy(battleLog = log(state, "Iron Ward is already maxed.")) else h.copy(wardRank = h.wardRank + 1, defense = h.defense + 1)
            "flame" -> if (h.flameRank >= 3) return state.copy(battleLog = log(state, "Flame Mastery is already maxed.")) else h.copy(flameRank = h.flameRank + 1)
            else -> return state
        }
        return state.copy(hero = updated.copy(skillPoints = h.skillPoints - 1), battleLog = log(state, "Skill unlocked: $skill. Skill points remaining: ${h.skillPoints - 1}."))
    }

    fun travel(state: GameState, areaId: String): GameState {
        val area = WorldMap.areas.firstOrNull { it.id == areaId } ?: return state
        if (state.hero.totalVictories < area.unlockVictories) return state.copy(battleLog = log(state, "${area.name} unlocks after ${area.unlockVictories} victories."))
        val updated = state.copy(currentArea = areaId, battleOver = false, victory = false,
            battleLog = listOf("You travel to ${area.name}. ${area.subtitle}"))
        return updated.copy(enemy = nextEnemy(updated.hero.level, areaId))
    }

    fun chooseBranch(state: GameState, branch: String): GameState {
        if (state.selectedBranch.isNotEmpty()) return state.copy(battleLog = log(state, "Your story path is already chosen."))
        if (state.quests.none { it.id == "slime_hunter" && it.claimed }) return state.copy(battleLog = log(state, "Complete and claim Slime Hunter before choosing a path."))
        val label = if (branch == "crystal") "Crystal Trail" else "Ashen Oath"
        val chosen = if (branch == "crystal") "cave_path" else "ridge_path"
        return state.copy(selectedBranch = branch, battleLog = log(state, "You chose the $label. Your quest path is set."),
            quests = state.quests.map { q -> if (q.id == chosen) q.copy(progress = 0) else q })
    }

    fun buyPotion(state: GameState): GameState = if (state.hero.gold < 15)
        state.copy(battleLog = log(state, "You need 15 Gold."))
    else state.copy(hero = state.hero.copy(gold = state.hero.gold - 15, potions = state.hero.potions + 1),
        quests = state.quests.map { if (it.id == "supply_run" && !it.claimed) it.copy(progress = (state.hero.potions + 1).coerceAtMost(it.goal)) else it },
        battleLog = log(state, "Bought a potion for 15 Gold."))

    fun claimQuest(state: GameState, id: String): GameState {
        val q = state.quests.firstOrNull { it.id == id } ?: return state
        if (q.claimed || q.progress < q.goal || (q.prerequisite.isNotEmpty() && state.quests.none { it.id == q.prerequisite && it.claimed }))
            return state.copy(battleLog = log(state, "Quest not ready to claim."))
        return state.copy(hero = state.hero.copy(gold = state.hero.gold + q.rewardGold, gems = state.hero.gems + q.rewardGems,
            questsCompleted = state.hero.questsCompleted + 1), quests = state.quests.map { if (it.id == id) it.copy(claimed = true) else it },
            battleLog = log(state, "Quest complete: ${q.title}. +${q.rewardGold} Gold, +${q.rewardGems} Gems."))
    }

    fun claimDaily(state: GameState, today: String): GameState = if (state.dayStamp == today && state.dailyClaimed) state
    else state.copy(hero = state.hero.copy(gold = state.hero.gold + 20, gems = state.hero.gems + 1), dayStamp = today,
        dailyClaimed = true, battleLog = log(state, "Daily reward: +20 Gold, +1 Gem."))

    private fun weaponBonus(name: String): Int = when (name) {
        "Flamebrand" -> 5
        "Starforged Blade" -> 8
        "Stormcaller Edge" -> 7
        else -> 0
    }

    private fun armorBonus(name: String): Int = when (name) {
        "Emberguard Armor" -> 5
        "Frostward Charm" -> 3
        "Windrunner Mantle" -> 2
        else -> 0
    }

    fun equipOwnedWeapon(state: GameState, name: String): GameState {
        val owned = name == "Traveler's Blade" || name in state.craftedItems || name == state.hero.weapon
        if (!owned) return state.copy(battleLog = log(state, "You do not own $name yet."))
        if (name == state.hero.weapon) return state.copy(battleLog = log(state, "$name is already equipped."))
        val h = state.hero
        val updated = h.copy(weapon = name, weaponRarity = when (name) {
            "Flamebrand" -> "Rare"
            "Starforged Blade", "Stormcaller Edge" -> "Legendary"
            else -> "Common"
        }, attack = (h.attack - weaponBonus(h.weapon) + weaponBonus(name)).coerceAtLeast(1))
        return state.copy(hero = updated, battleLog = log(state, "Equipped $name. ATK ${updated.attack} (equipment bonuses recalculated)."))
    }

    fun equipOwnedArmor(state: GameState, name: String): GameState {
        val owned = name == "Worn Leather" || name in state.craftedItems || name == state.hero.armor
        if (!owned) return state.copy(battleLog = log(state, "You do not own $name yet."))
        if (name == state.hero.armor) return state.copy(battleLog = log(state, "$name is already equipped."))
        val h = state.hero
        val updated = h.copy(armor = name, armorRarity = when (name) {
            "Frostward Charm" -> "Legendary"
            "Emberguard Armor", "Windrunner Mantle" -> if (name == "Windrunner Mantle") "Epic" else "Epic"
            else -> "Common"
        }, defense = (h.defense - armorBonus(h.armor) + armorBonus(name)).coerceAtLeast(0))
        return state.copy(hero = updated, battleLog = log(state, "Equipped $name. DEF ${updated.defense} (equipment bonuses recalculated)."))
    }

    fun equipWeapon(state: GameState): GameState {
        val h = state.hero
        if ("Flamebrand" in state.craftedItems) return equipOwnedWeapon(state, "Flamebrand")
        if (h.gems < 5) return state.copy(battleLog = log(state, "Flamebrand costs 5 Gems."))
        val purchased = state.copy(hero = h.copy(gems = h.gems - 5), craftedItems = state.craftedItems + "Flamebrand")
        return equipOwnedWeapon(purchased, "Flamebrand").copy(battleLog = log(purchased, "Purchased and equipped Flamebrand for 5 Gems."))
    }

    fun craftWeapon(state: GameState): GameState {
        if ("Starforged Blade" in state.craftedItems) return state.copy(battleLog = log(state, "Starforged Blade has already been crafted."))
        if ((state.inventory["Slime Core"] ?: 0) < 3 || (state.inventory["Ember Fur"] ?: 0) < 2 || state.hero.gold < 40)
            return state.copy(battleLog = log(state, "Need 3 Slime Cores, 2 Ember Fur, and 40 Gold."))
        val inv = state.inventory.toMutableMap(); inv["Slime Core"] = inv.getValue("Slime Core") - 3; inv["Ember Fur"] = inv.getValue("Ember Fur") - 2
        val h = state.hero
        val updated = h.copy(gold = h.gold - 40, weapon = "Starforged Blade", weaponRarity = "Epic", attack = (h.attack - weaponBonus(h.weapon) + weaponBonus("Starforged Blade")).coerceAtLeast(1))
        return state.copy(hero = updated, inventory = inv, craftedItems = state.craftedItems + "Starforged Blade", battleLog = log(state, "Crafted and equipped Epic Starforged Blade. Equipment stats recalculated; no bonus stacking."))
    }

    fun craftArmor(state: GameState): GameState {
        if ("Emberguard Armor" in state.craftedItems) return state.copy(battleLog = log(state, "Emberguard Armor has already been crafted."))
        if ((state.inventory["Goblin Ear"] ?: 0) < 2 || (state.inventory["Obsidian Shard"] ?: 0) < 2 || state.hero.gold < 35)
            return state.copy(battleLog = log(state, "Need 2 Goblin Ears, 2 Obsidian Shards, and 35 Gold."))
        val inv = state.inventory.toMutableMap(); inv["Goblin Ear"] = inv.getValue("Goblin Ear") - 2; inv["Obsidian Shard"] = inv.getValue("Obsidian Shard") - 2
        val h = state.hero
        val updated = h.copy(gold = h.gold - 35, armor = "Emberguard Armor", armorRarity = "Epic", defense = (h.defense - armorBonus(h.armor) + armorBonus("Emberguard Armor")).coerceAtLeast(0))
        return state.copy(hero = updated, inventory = inv, craftedItems = state.craftedItems + "Emberguard Armor", battleLog = log(state, "Crafted and equipped Epic Emberguard Armor. Equipment stats recalculated; no bonus stacking."))
    }
}
