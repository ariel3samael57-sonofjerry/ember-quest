package com.emberquest.game

import android.os.Bundle
import android.media.AudioManager
import android.media.ToneGenerator
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val Night = Color(0xFF111827)
private val Panel = Color(0xFF1F2937)
private val Ember = Color(0xFFF59E0B)
private val Mint = Color(0xFF34D399)
private val Cyan = Color(0xFF67E8F9)
private fun panelColor(state: GameState) = if (state.highContrast) Color.Black else Panel

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { MaterialTheme(colorScheme = darkColorScheme(primary = Ember, background = Night, surface = Panel)) { RPGScreen(SaveStore(applicationContext)) } }
    }
}

@Composable
fun RPGScreen(saveStore: SaveStore) {
    var state by remember { mutableStateOf(GameState()) }
    var loaded by remember { mutableStateOf(false) }
    var saveRecoveryWarning by remember { mutableStateOf(false) }
    var saveWriteWarning by remember { mutableStateOf(false) }
    var tab by remember { mutableStateOf("Battle") }
    val tone = remember { ToneGenerator(AudioManager.STREAM_MUSIC, 35) }
    DisposableEffect(Unit) { onDispose { tone.release() } }
    LaunchedEffect(state.battleLog.lastOrNull(), state.soundEnabled) {
        if (state.soundEnabled && state.battleLog.isNotEmpty()) tone.startTone(ToneGenerator.TONE_PROP_BEEP, 65)
    }
    LaunchedEffect(Unit) { val restored = saveStore.load(); state = restored ?: GameState(); saveRecoveryWarning = saveStore.recoveredCorruptSave; loaded = true }
    LaunchedEffect(state, loaded) { if (loaded) { saveStore.save(state); saveWriteWarning = saveStore.saveFailed } }
    fun update(transform: (GameState) -> GameState) { state = transform(state) }
    val area = WorldMap.areas.firstOrNull { it.id == state.currentArea } ?: WorldMap.areas.first()

    Surface(Modifier.fillMaxSize(), color = Night) {
        Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                Column { Text("EMBER QUEST", style = TextStyle(color = Ember, fontSize = 24.sp, fontWeight = FontWeight.Black, shadow = Shadow(color = Ember.copy(alpha = 0.55f), offset = Offset(0f, 0f), blurRadius = 14f))); Text("v${BuildConfig.VERSION_NAME} · ${area.name}", color = Color.LightGray, fontSize = if (state.largeText) 15.sp else 12.sp) }
                Column(horizontalAlignment = Alignment.End) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) { GameIcon(GameIconKind.COIN); Text("${state.hero.gold}", color = Ember, fontWeight = FontWeight.Bold) }
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) { GameIcon(GameIconKind.GEM); Text("${state.hero.gems}", color = Cyan, fontWeight = FontWeight.Bold) }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())) {
                listOf("Battle", "World Map", "Quests", "Character", "Inventory", "Skill Tree", "Crafting", "Shop", "Settings").forEach { label ->
                    FilterChip(selected = tab == label, onClick = { tab = label }, label = { Text(label, fontSize = 11.sp) })
                }
            }
            if (saveWriteWarning) {
                Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF7F1D1D)), shape = RoundedCornerShape(12.dp)) {
                    Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("SAVE NOT WRITTEN", color = Color.White, fontWeight = FontWeight.Bold)
                        Text("Your latest progress could not be saved locally. Check free device storage and available app storage permissions, then try again.", color = Color.White, fontSize = 12.sp)
                    }
                }
            }
            if (saveRecoveryWarning) {
                Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF78350F)), shape = RoundedCornerShape(12.dp)) {
                    Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("SAVE RECOVERY", color = Color.White, fontWeight = FontWeight.Bold)
                        Text("A save could not be read. The game restored an earlier save when available; otherwise it started fresh. A diagnostic copy was preserved when possible. If this was unexpected, do not clear app data; contact support with the backup file.", color = Color.White, fontSize = 12.sp)
                    }
                }
            }
            if (!state.tutorialSeen) {
                Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text("WELCOME, WANDERER", color = Ember, fontWeight = FontWeight.Bold, fontSize = if (state.largeText) 20.sp else 16.sp)
                        Text("Fight enemies with Attack, reduce incoming damage with Defend, and use potions to heal. Victories earn Gold, XP, and materials. Explore regions, claim quests, craft gear, and challenge bosses after 3 victories.", color = Color.White, fontSize = if (state.largeText) 16.sp else 13.sp)
                        Button(onClick = { update { BattleEngine.setTutorialSeen(it) } }, modifier = Modifier.fillMaxWidth()) { Text("Begin adventure") }
                    }
                }
            }
            when (tab) {
                "Battle" -> BattlePanel(state, { update { old -> BattleEngine.act(old, it) } }, { update { BattleEngine.startNext(it) } }, { update { BattleEngine.claimDaily(it, isoToday()) } }, { update { BattleEngine.challengeBoss(it) } }, { update { BattleEngine.challengeStoryEncounter(it) } })
                "World Map" -> WorldMapPanel(state, { id -> update { BattleEngine.travel(it, id) }; tab = "Battle" }, { branch -> update { BattleEngine.chooseBranch(it, branch) } })
                "Quests" -> QuestPanel(state, { id -> update { BattleEngine.claimQuest(it, id) } })
                "Character" -> CharacterPanel(state, { update { BattleEngine.upgradeWeapon(it) } }, { update { BattleEngine.upgradeArmor(it) } }, { update { BattleEngine.challengeStoryEncounter(it) }; tab = "Battle" }, { name -> update { BattleEngine.equipOwnedWeapon(it, name) } }, { name -> update { BattleEngine.equipOwnedArmor(it, name) } })
                "Inventory" -> InventoryPanel(state)
                "Skill Tree" -> SkillTreePanel(state, { skill -> update { BattleEngine.purchaseSkill(it, skill) } })
                "Crafting" -> CraftingPanel(state, { update { BattleEngine.craftWeapon(it) } }, { update { BattleEngine.craftArmor(it) } }, { update { BattleEngine.craftFrostwardCharm(it) } }, { update { BattleEngine.craftStormcallerEdge(it) } }, { update { BattleEngine.craftWindrunnerMantle(it) } })
                "Shop" -> ShopPanel(state, { update { BattleEngine.buyPotion(it) } }, { update { BattleEngine.equipWeapon(it) } }, { update { BattleEngine.temperWeapon(it) } }, { update { BattleEngine.temperArmor(it) } })
                "Settings" -> SettingsPanel(state, { enabled -> update { BattleEngine.setLargeText(it, enabled) } }, { enabled -> update { BattleEngine.setHighContrast(it, enabled) } }, { enabled -> update { BattleEngine.setSoundEnabled(it, enabled) } }, { value -> update { BattleEngine.setCriticalChance(it, value) } }, { value -> update { BattleEngine.setDodgeChance(it, value) } }, { update { it.copy(tutorialSeen = false) } })
            }
            Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
                Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("HERO STATUS", color = Ember, fontWeight = FontWeight.Bold)
                    Text("${state.hero.name} · Level ${state.hero.level}", fontWeight = FontWeight.SemiBold)
                    Meter("HP", state.hero.hp, state.hero.maxHp, Mint)
                    Meter("XP", state.hero.xp, state.hero.level * 40, Ember)
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) { Text("ATK ${state.hero.attack}"); Text("DEF ${state.hero.defense}"); Text("Potions ${state.hero.potions}") }
                }
            }
            Text("Offline single-player prototype. Ads, real-money billing, and cloud saves are not connected.", color = Color.LightGray, fontSize = 11.sp)
        }
    }
}

@Composable
private fun BattlePanel(state: GameState, onAction: (PlayerAction) -> Unit, onNext: () -> Unit, onDaily: () -> Unit, onBoss: () -> Unit, onStory: () -> Unit) {
    val area = WorldMap.areas.firstOrNull { it.id == state.currentArea } ?: WorldMap.areas.first()
    Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.MAP); Text(area.name.uppercase(), color = Ember, fontWeight = FontWeight.Bold) }
            BattleScene(state)
            Text(if (state.battleOver && state.victory) "VICTORY" else if (state.battleOver) "DEFEAT" else if (state.enemy.isBoss) "BOSS ENCOUNTER" else "ENCOUNTER", fontSize = if (state.largeText) 27.sp else 22.sp, fontWeight = FontWeight.Black)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.MONSTER); Text(state.enemy.name, fontSize = 18.sp, fontWeight = FontWeight.Bold) }
            Meter("Enemy HP", state.enemy.hp, state.enemy.maxHp, Color(0xFFF87171))
            if (!state.battleOver) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    Button(onClick = { onAction(PlayerAction.ATTACK) }, modifier = Modifier.weight(1f)) { GameIcon(GameIconKind.SWORD); Spacer(Modifier.width(6.dp)); Text("Attack") }
                    OutlinedButton(onClick = { onAction(PlayerAction.DEFEND) }, modifier = Modifier.weight(1f)) { GameIcon(GameIconKind.SHIELD); Spacer(Modifier.width(6.dp)); Text("Defend") }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                    OutlinedButton(onClick = { onAction(PlayerAction.QUICK_STRIKE) }, enabled = state.quickStrikeCooldown <= 1, modifier = Modifier.weight(1f)) { GameIcon(GameIconKind.BOLT); Spacer(Modifier.width(6.dp)); Text(if (state.quickStrikeCooldown > 1) "Quick Strike (${state.quickStrikeCooldown - 1})" else "Quick Strike") }
                    OutlinedButton(onClick = { onAction(PlayerAction.FIREBURST) }, enabled = state.fireburstCooldown <= 1, modifier = Modifier.weight(1f)) { GameIcon(GameIconKind.FLAME); Spacer(Modifier.width(6.dp)); Text(if (state.fireburstCooldown > 1) "Fireburst (${state.fireburstCooldown - 1})" else "Fireburst") }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                    OutlinedButton(onClick = { onAction(PlayerAction.EVADE) }, enabled = state.evadeCooldown <= 1, modifier = Modifier.weight(1f)) { GameIcon(GameIconKind.WIND); Spacer(Modifier.width(6.dp)); Text(if (state.evadeCooldown > 1) "Evasive Roll (${state.evadeCooldown - 1})" else "Evasive Roll") }
                    OutlinedButton(onClick = { onAction(PlayerAction.POTION) }, enabled = state.hero.potions > 0 && state.hero.hp < state.hero.maxHp, modifier = Modifier.weight(1f)) { GameIcon(GameIconKind.POTION); Spacer(Modifier.width(6.dp)); Text("Potion (${state.hero.potions})") }
                }
            } else Button(onClick = onNext, modifier = Modifier.fillMaxWidth()) { Text(if (state.victory) "Continue adventure" else "Rest & retry") }
            if (state.battleOver) {
                OutlinedButton(onClick = onBoss, enabled = state.hero.totalVictories >= 3, modifier = Modifier.fillMaxWidth()) {
                    Text(if (state.hero.totalVictories < 3) "Boss Challenge · unlock at 3 victories" else "Challenge regional boss (+75 Gold, +60 XP)")
                }
            }
            OutlinedButton(onClick = onStory, enabled = state.battleOver && state.storyChapter < 2, modifier = Modifier.fillMaxWidth()) { Text(if (state.storyChapter >= 2) "Story arc complete" else "Story Encounter · Chapter ${state.storyChapter + 1}/2") }
            OutlinedButton(onClick = onDaily, modifier = Modifier.fillMaxWidth()) { Text("Claim daily reward (+20 Gold, +1 Gem)") }
            Divider(color = Color.DarkGray)
            if (state.enemyBurnTurns > 0) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.FLAME); Text("Enemy burning · ${state.enemyBurnTurns} tick(s) remaining", color = Ember, fontSize = 12.sp) }
            if (state.heroChillTurns > 0) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.SNOW); Text("Chilled · ${state.heroChillTurns} turn(s)", color = Cyan, fontSize = 12.sp) }
            if (state.heroShockTurns > 0) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.BOLT); Text("Shocked · next attack weakened", color = Ember, fontSize = 12.sp) }
            if (state.enemy.isBoss && !state.battleOver) Text("Boss signature move every third enemy turn. Watch the battle log for its name.", color = Color(0xFFFCA5A5), fontSize = 12.sp)
            if (!state.battleOver) Text("Skills: Quick Strike · Fireburst · Evasive Roll. Random criticals and dodges use your Settings probabilities.", color = Color.LightGray, fontSize = 11.sp)
            Text("BATTLE LOG", color = Ember, fontWeight = FontWeight.Bold, fontSize = 12.sp)
            state.battleLog.takeLast(6).forEach { Text("• $it", color = Color(0xFFE5E7EB), fontSize = 13.sp) }
        }
    }
}

@Composable
private fun WorldMapPanel(state: GameState, onTravel: (String) -> Unit, onBranch: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("WORLD MAP", color = Ember, fontWeight = FontWeight.Bold)
        Text("Explore four regions. New areas unlock as your victory count grows.", color = Color.LightGray, fontSize = 12.sp)
        WorldMap.areas.forEach { area ->
            val unlocked = state.hero.totalVictories >= area.unlockVictories
            Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
                Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    AreaBanner(area, state.highContrast)
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(if (area.id == state.currentArea) GameIconKind.PIN else GameIconKind.MAP); Text(area.name, fontWeight = FontWeight.Bold) }
                    Text(area.subtitle, color = Color.LightGray, fontSize = 12.sp)
                    Text(if (unlocked) "Unlocked" else "Unlock at ${area.unlockVictories} victories", color = if (unlocked) Mint else Color.LightGray, fontSize = 12.sp)
                    Button(onClick = { onTravel(area.id) }, enabled = unlocked && area.id != state.currentArea, modifier = Modifier.fillMaxWidth()) { Text(if (area.id == state.currentArea) "Current region" else if (unlocked) "Travel here" else "Locked") }
                }
            }
        }
        Divider(color = Color.DarkGray)
        Text("STORY CHOICE", color = Ember, fontWeight = FontWeight.Bold)
        if (state.selectedBranch.isEmpty()) {
            Text("After claiming Slime Hunter, choose one permanent quest path.", color = Color.LightGray, fontSize = 12.sp)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { onBranch("crystal") }, enabled = state.quests.any { it.id == "slime_hunter" && it.claimed }, modifier = Modifier.weight(1f)) { Text("Crystal Trail") }
                OutlinedButton(onClick = { onBranch("ember") }, enabled = state.quests.any { it.id == "slime_hunter" && it.claimed }, modifier = Modifier.weight(1f)) { Text("Ashen Oath") }
            }
        } else Text("Path chosen: ${if (state.selectedBranch == "crystal") "Crystal Trail" else "Ashen Oath"}. This choice is permanent in this save.")
    }
}

@Composable
private fun QuestPanel(state: GameState, onClaim: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("QUEST JOURNAL", color = Ember, fontWeight = FontWeight.Bold)
        state.quests.filter { it.branch.isEmpty() || state.selectedBranch.isEmpty() || it.branch == state.selectedBranch }.forEach { q ->
            val prerequisiteMet = q.prerequisite.isEmpty() || state.quests.any { it.id == q.prerequisite && it.claimed }
            Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
                Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(q.title, fontWeight = FontWeight.Bold)
                    Text(q.description, color = Color.LightGray, fontSize = 12.sp)
                    Meter("Progress", q.progress, q.goal, Ember)
                    Text("Reward: ${q.rewardGold} Gold · ${q.rewardGems} Gems", fontSize = 12.sp)
                    Button(onClick = { onClaim(q.id) }, enabled = !q.claimed && q.progress >= q.goal && prerequisiteMet, modifier = Modifier.fillMaxWidth()) { Text(if (q.claimed) "Claimed" else if (!prerequisiteMet) "Complete prerequisite first" else "Claim reward") }
                }
            }
        }
        if (state.selectedBranch.isEmpty()) Text("Choose a story path on the World Map to reveal branch-specific quests.", color = Color.LightGray, fontSize = 12.sp)
    }
}

@Composable
private fun SkillTreePanel(state: GameState, onPurchase: (String) -> Unit) {
    val h = state.hero
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("SKILL TREE", color = Ember, fontWeight = FontWeight.Bold)
        Text("Spend skill points earned at each level-up. Each skill has three ranks.", color = Color.LightGray, fontSize = if (state.largeText) 15.sp else 12.sp)
        Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Available skill points: ${h.skillPoints}", color = Ember, fontWeight = FontWeight.Bold)
                SkillRow("Power Strike", "+2 attack per rank", h.powerRank, h.skillPoints > 0, { onPurchase("power") })
                Divider(color = Color.DarkGray)
                SkillRow("Vitality", "+10 max HP per rank", h.vitalityRank, h.skillPoints > 0, { onPurchase("vitality") })
                Divider(color = Color.DarkGray)
                SkillRow("Iron Ward", "Reduce incoming damage by 1 per rank", h.wardRank, h.skillPoints > 0, { onPurchase("ward") })
                Divider(color = Color.DarkGray)
                SkillRow("Flame Mastery", "Attacks ignite enemies for damage over time", h.flameRank, h.skillPoints > 0, { onPurchase("flame") })
            }
        }
        Text("Current bonuses: Power ${h.powerRank}/3 · Vitality ${h.vitalityRank}/3 · Ward ${h.wardRank}/3 · Flame ${h.flameRank}/3", color = Color.LightGray, fontSize = 12.sp)
    }
}

@Composable
private fun SkillRow(title: String, description: String, rank: Int, hasPoints: Boolean, onPurchase: () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, fontWeight = FontWeight.Bold)
            Text(description, color = Color.LightGray, fontSize = 12.sp)
            Text("Rank $rank / 3", color = Ember, fontSize = 12.sp)
        }
        Button(onClick = onPurchase, enabled = hasPoints && rank < 3) { Text(if (rank >= 3) "MAX" else "Unlock") }
    }
}

@Composable
private fun CharacterPanel(state: GameState, onWeaponUpgrade: () -> Unit, onArmorUpgrade: () -> Unit, onStory: () -> Unit, onEquipWeapon: (String) -> Unit, onEquipArmor: (String) -> Unit) {
    val h = state.hero
    Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("CHARACTER & EQUIPMENT", color = Ember, fontWeight = FontWeight.Bold)
            Text("${h.name} · Level ${h.level}", fontWeight = FontWeight.Bold)
            Meter("Health", h.hp, h.maxHp, Mint)
            Text("ATK ${h.attack} · DEF ${h.defense} · Crit ${(state.criticalChance * 100).toInt()}% · Dodge ${(state.dodgeChance * 100).toInt()}%")
            Divider(color = Color.DarkGray)
            Text("Weapon: ${h.weapon} (${h.weaponRarity}) · Upgrade ${h.weaponUpgradeLevel}/3")
            Text("Next upgrade: +2 ATK · costs ${40 + h.weaponUpgradeLevel * 35} Gold and a material.", color = Color.LightGray, fontSize = 12.sp)
            Button(onClick = onWeaponUpgrade, enabled = h.weaponUpgradeLevel < 3 && h.gold >= 40 + h.weaponUpgradeLevel * 35 && (state.inventory[if (h.weaponUpgradeLevel == 0) "Slime Core" else if (h.weaponUpgradeLevel == 1) "Ancient Rune" else "Warden Plate"] ?: 0) > 0, modifier = Modifier.fillMaxWidth()) { Text(if (h.weaponUpgradeLevel >= 3) "Weapon MAX" else "Upgrade weapon") }
            Text("Armor: ${h.armor} (${h.armorRarity}) · Upgrade ${h.armorUpgradeLevel}/3")
            Text("Next upgrade: +1 DEF · costs ${35 + h.armorUpgradeLevel * 30} Gold and a material.", color = Color.LightGray, fontSize = 12.sp)
            Button(onClick = onArmorUpgrade, enabled = h.armorUpgradeLevel < 3 && h.gold >= 35 + h.armorUpgradeLevel * 30 && (state.inventory[if (h.armorUpgradeLevel == 0) "Goblin Ear" else if (h.armorUpgradeLevel == 1) "Warden Plate" else "Ancient Rune"] ?: 0) > 0, modifier = Modifier.fillMaxWidth()) { Text(if (h.armorUpgradeLevel >= 3) "Armor MAX" else "Upgrade armor") }
            Divider(color = Color.DarkGray)
            Text("OWNED WEAPONS", color = Ember, fontWeight = FontWeight.Bold)
            val ownedWeapons = (listOf("Traveler's Blade") + state.craftedItems.filter { it in listOf("Flamebrand", "Starforged Blade", "Stormcaller Edge") }).distinct()
            ownedWeapons.forEach { item ->
                val bonus = when (item) { "Flamebrand" -> 5; "Starforged Blade" -> 8; "Stormcaller Edge" -> 7; else -> 0 }
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Column(Modifier.weight(1f)) { Text(item, fontWeight = FontWeight.Medium); Text("Equipment bonus: +$bonus ATK", color = Color.LightGray, fontSize = 12.sp) }
                    OutlinedButton(onClick = { onEquipWeapon(item) }, enabled = item != h.weapon) { Text(if (item == h.weapon) "Equipped" else "Equip") }
                }
            }
            Text("OWNED ARMOR", color = Ember, fontWeight = FontWeight.Bold)
            val ownedArmor = (listOf("Worn Leather") + state.craftedItems.filter { it in listOf("Emberguard Armor", "Frostward Charm", "Windrunner Mantle") }).distinct()
            ownedArmor.forEach { item ->
                val bonus = when (item) { "Emberguard Armor" -> 5; "Frostward Charm" -> 3; "Windrunner Mantle" -> 2; else -> 0 }
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Column(Modifier.weight(1f)) { Text(item, fontWeight = FontWeight.Medium); Text("Equipment bonus: +$bonus DEF", color = Color.LightGray, fontSize = 12.sp) }
                    OutlinedButton(onClick = { onEquipArmor(item) }, enabled = item != h.armor) { Text(if (item == h.armor) "Equipped" else "Equip") }
                }
            }
            Text("Equipment comparison subtracts the old item's listed bonus before applying the new item's bonus, preventing repeated equip/craft stat stacking. Upgrade ranks remain attached to the weapon/armor slot.", color = Color.LightGray, fontSize = 12.sp)
            Divider(color = Color.DarkGray)
            Text("STORY JOURNAL", color = Ember, fontWeight = FontWeight.Bold)
            Text(if (state.storyChapter >= 2) "Story arc complete — both chapters finished." else "Chapter ${state.storyChapter + 1} of 2 · ${if (state.storyChapter == 0) "The Broken Beacon — defeat the Beacon Sentinel." else "The Sealed Gate — defeat the Gate Warden Elite."}", color = Color.White)
            Text("Story progression: ${state.storyChapter}/2 chapters completed")
            Text("Story encounters unlock rare materials and additional rewards. Start them from Battle after an encounter ends.", color = Color.LightGray, fontSize = 12.sp)
            OutlinedButton(onClick = onStory, enabled = state.battleOver && state.storyChapter < 2, modifier = Modifier.fillMaxWidth()) { Text("Begin next story encounter") }
        }
    }
}

@Composable
private fun InventoryPanel(state: GameState) {
    Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("INVENTORY", color = Ember, fontWeight = FontWeight.Bold)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.POTION); Text("Healing Potions: ${state.hero.potions}") }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.SWORD); Text("Weapon: ${state.hero.weapon} · ${state.hero.weaponRarity}") }
            Text("Weapon bonuses: Flamebrand +5 ATK; Starforged Blade +8 ATK when crafted. Current ATK is ${state.hero.attack}.", fontSize = if (state.largeText) 15.sp else 12.sp, color = Color.LightGray)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.SHIELD); Text("Armor: ${state.hero.armor} · ${state.hero.armorRarity}") }
            Text("Armor comparison: Emberguard Armor grants +5 DEF when crafted; current DEF is ${state.hero.defense}.", fontSize = if (state.largeText) 15.sp else 12.sp, color = Color.LightGray)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.COIN); Text("Gold: ${state.hero.gold}"); GameIcon(GameIconKind.GEM); Text("Gems: ${state.hero.gems} · Shards: ${state.hero.shards}") }
            Divider(color = Color.DarkGray); Text("Monster drops & rare loot", fontWeight = FontWeight.Bold)
            Text("Rare drops depend on the enemy family. Ancient Runes and Warden Plates are used for upgrades.", color = Color.LightGray, fontSize = 12.sp)
            state.inventory.forEach { (name, count) -> Text("$name × $count") }
            Text("Victories: ${state.hero.totalVictories} · Quests completed: ${state.hero.questsCompleted}", fontSize = 12.sp)
        }
    }
}

@Composable
private fun CraftingPanel(state: GameState, onWeapon: () -> Unit, onArmor: () -> Unit, onFrost: () -> Unit, onStorm: () -> Unit, onWind: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("FORGE & CRAFTING", color = Ember, fontWeight = FontWeight.Bold)
        Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.STAR); Text("Starforged Blade · EPIC", fontWeight = FontWeight.Bold) }
                Text("Recipe: 3 Slime Cores + 2 Ember Fur + 40 Gold", color = Color.LightGray, fontSize = 12.sp)
                Text("Permanently replaces current weapon. ATK +8.")
                Button(onClick = onWeapon, enabled = "Starforged Blade" !in state.craftedItems && (state.inventory["Slime Core"] ?: 0) >= 3 && (state.inventory["Ember Fur"] ?: 0) >= 2 && state.hero.gold >= 40, modifier = Modifier.fillMaxWidth()) { Text(if ("Starforged Blade" in state.craftedItems) "Already crafted" else "Craft Starforged Blade") }
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.SHIELD); Text("Emberguard Armor · EPIC", fontWeight = FontWeight.Bold) }
                Text("Recipe: 2 Goblin Ears + 2 Obsidian Shards + 35 Gold", color = Color.LightGray, fontSize = 12.sp)
                Text("Permanently replaces current armor. DEF +5.")
                Button(onClick = onArmor, enabled = "Emberguard Armor" !in state.craftedItems && (state.inventory["Goblin Ear"] ?: 0) >= 2 && (state.inventory["Obsidian Shard"] ?: 0) >= 2 && state.hero.gold >= 35, modifier = Modifier.fillMaxWidth()) { Text(if ("Emberguard Armor" in state.craftedItems) "Already crafted" else "Craft Emberguard Armor") }
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.SNOW); Text("Frostward Charm · LEGENDARY", fontWeight = FontWeight.Bold) }
                Text("Recipe: 2 Frost Cores + 2 Frost Crystals + 55 Gold · DEF +3 and reduces boss status duration.", color = Color.LightGray, fontSize = 12.sp)
                Button(onClick = onFrost, enabled = "Frostward Charm" !in state.craftedItems && (state.inventory["Frost Core"] ?: 0) >= 2 && (state.inventory["Frost Crystal"] ?: 0) >= 2 && state.hero.gold >= 55, modifier = Modifier.fillMaxWidth()) { Text(if ("Frostward Charm" in state.craftedItems) "Already crafted" else "Craft Frostward Charm") }
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.BOLT); Text("Stormcaller Edge · LEGENDARY", fontWeight = FontWeight.Bold) }
                Text("Recipe: 2 Storm Scales + 2 Storm Essences + 60 Gold · ATK +7 and +8% critical chance.", color = Color.LightGray, fontSize = 12.sp)
                Button(onClick = onStorm, enabled = "Stormcaller Edge" !in state.craftedItems && (state.inventory["Storm Scale"] ?: 0) >= 2 && (state.inventory["Storm Essence"] ?: 0) >= 2 && state.hero.gold >= 60, modifier = Modifier.fillMaxWidth()) { Text(if ("Stormcaller Edge" in state.craftedItems) "Already crafted" else "Craft Stormcaller Edge") }
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(14.dp)) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { GameIcon(GameIconKind.WIND); Text("Windrunner Mantle · EPIC", fontWeight = FontWeight.Bold) }
                Text("Recipe: 3 Ember Fur + 1 Storm Scale + 45 Gold · DEF +2 and +12% dodge chance.", color = Color.LightGray, fontSize = 12.sp)
                Button(onClick = onWind, enabled = "Windrunner Mantle" !in state.craftedItems && (state.inventory["Ember Fur"] ?: 0) >= 3 && (state.inventory["Storm Scale"] ?: 0) >= 1 && state.hero.gold >= 45, modifier = Modifier.fillMaxWidth()) { Text(if ("Windrunner Mantle" in state.craftedItems) "Already crafted" else "Craft Windrunner Mantle") }
            }
        }
        Text("Equipment rarity: Common → Rare → Epic → Legendary. Crafting is offline and local to this device.", color = Color.LightGray, fontSize = 12.sp)
    }
}

@Composable
private fun ShopPanel(state: GameState, onPotion: () -> Unit, onWeapon: () -> Unit, onTemperWeapon: () -> Unit, onTemperArmor: () -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("CAMP TRADER", color = Ember, fontWeight = FontWeight.Bold)
            Text("Healing Potion · restores up to 35 HP"); Text("Price: 15 Gold")
            Button(onClick = onPotion, enabled = state.hero.gold >= 15, modifier = Modifier.fillMaxWidth()) { Text("Buy potion") }
            Divider(color = Color.DarkGray)
            Text("Flamebrand · Rare blade"); Text("Price: 5 Gems · ATK +5 · one-time purchase")
            Button(onClick = onWeapon, enabled = state.hero.gems >= 5 && state.hero.weapon != "Flamebrand" && "Starforged Blade" !in state.craftedItems, modifier = Modifier.fillMaxWidth()) { Text("Buy Flamebrand") }
            Divider(color = Color.DarkGray)
            Text("Gear Tempering · repeatable, cost grows each time")
            Text("Weapon temper +${state.hero.weaponTemperLevel} · next: ${BattleEngine.temperCost(state.hero.weaponTemperLevel)} Gold for ATK +1")
            Button(onClick = onTemperWeapon, enabled = state.hero.gold >= BattleEngine.temperCost(state.hero.weaponTemperLevel), modifier = Modifier.fillMaxWidth()) { Text("Temper weapon") }
            Text("Armor temper +${state.hero.armorTemperLevel} · next: ${BattleEngine.temperCost(state.hero.armorTemperLevel)} Gold for DEF +1")
            Button(onClick = onTemperArmor, enabled = state.hero.gold >= BattleEngine.temperCost(state.hero.armorTemperLevel), modifier = Modifier.fillMaxWidth()) { Text("Temper armor") }
            Divider(color = Color.DarkGray)
            Text("Premium currency purchases, ads, and subscriptions are not enabled in this development build.", fontSize = 12.sp, color = Color.LightGray)
        }
    }
}

@Composable
private fun SettingsPanel(state: GameState, onLargeText: (Boolean) -> Unit, onContrast: (Boolean) -> Unit, onSound: (Boolean) -> Unit, onCrit: (Double) -> Unit, onDodge: (Double) -> Unit, onReplayTutorial: () -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = panelColor(state)), shape = RoundedCornerShape(16.dp)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Text("SETTINGS & ACCESSIBILITY", color = Ember, fontWeight = FontWeight.Bold, fontSize = if (state.largeText) 20.sp else 16.sp)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.weight(1f)) { Text("Larger text", fontWeight = FontWeight.SemiBold); Text("Increase important labels and instructions.", color = Color.LightGray, fontSize = if (state.largeText) 15.sp else 12.sp) }
                Switch(checked = state.largeText, onCheckedChange = onLargeText)
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.weight(1f)) { Text("High contrast panels", fontWeight = FontWeight.SemiBold); Text("Use black panels for stronger contrast.", color = Color.LightGray, fontSize = if (state.largeText) 15.sp else 12.sp) }
                Switch(checked = state.highContrast, onCheckedChange = onContrast)
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.weight(1f)) { Text("Sound effects", fontWeight = FontWeight.SemiBold); Text("Play a short tone when the battle log changes.", color = Color.LightGray, fontSize = if (state.largeText) 15.sp else 12.sp) }
                Switch(checked = state.soundEnabled, onCheckedChange = onSound)
            }
            Text("Critical chance · ${(state.criticalChance * 100).toInt()}%", fontWeight = FontWeight.SemiBold)
            Slider(value = state.criticalChance.toFloat(), onValueChange = { onCrit(it.toDouble()) }, valueRange = 0f..0.50f, steps = 9)
            Text("Dodge chance · ${(state.dodgeChance * 100).toInt()}%", fontWeight = FontWeight.SemiBold)
            Slider(value = state.dodgeChance.toFloat(), onValueChange = { onDodge(it.toDouble()) }, valueRange = 0f..0.40f, steps = 7)
            Text("Equipment bonuses: Stormcaller Edge +8% crit; Windrunner Mantle +12% dodge. Flamebrand empowers Fireburst; Starforged Blade empowers Quick Strike.", color = Color.LightGray, fontSize = 12.sp)
            OutlinedButton(onClick = onReplayTutorial, modifier = Modifier.fillMaxWidth()) { Text("Replay tutorial") }
            Divider(color = Color.DarkGray)
            Text("Progress", color = Ember, fontWeight = FontWeight.Bold)
            Text("Regional bosses defeated: ${state.bossesDefeated}")
            Text("Victories: ${state.hero.totalVictories} · Quests claimed: ${state.hero.questsCompleted}")
            Text("Accessibility settings and progress are saved locally on this device.", color = Color.LightGray, fontSize = if (state.largeText) 15.sp else 12.sp)
        }
    }
}

@Composable
private fun Meter(label: String, value: Int, max: Int, color: Color) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) { Text(label, fontSize = 12.sp, color = Color.LightGray); Text("$value / $max", fontSize = 12.sp) }
        LinearProgressIndicator(progress = { if (max <= 0) 0f else (value.toFloat() / max).coerceIn(0f, 1f) }, modifier = Modifier.fillMaxWidth().height(8.dp), color = color, trackColor = Color(0xFF374151))
    }
}

private fun isoToday(): String {
    val cal = java.util.Calendar.getInstance()
    return "%04d-%02d-%02d".format(
        cal.get(java.util.Calendar.YEAR),
        cal.get(java.util.Calendar.MONTH) + 1,
        cal.get(java.util.Calendar.DAY_OF_MONTH),
    )
}
