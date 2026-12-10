package com.emberquest.game

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin

// ---------------------------------------------------------------------------
// Ember Quest drawn art layer (rc6 — advanced graphics pass).
// Everything is drawn in code with Compose Canvas: no image assets, no emoji,
// no new dependencies. Layered parallax backdrops, ambient particles, richer
// animated characters, combat effects driven by battle state/log, floating
// damage numbers, smooth HP drain, boss intro banner, victory/defeat
// treatments. Game logic, saves, text, and accessibility settings untouched;
// highContrast swaps gradients/particles for flat black, white outlines, and
// saturated simple shapes.
// ---------------------------------------------------------------------------

private val EmberOrange = Color(0xFFF59E0B)
private val EmberDeep = Color(0xFFB45309)
private val Steel = Color(0xFF94A3B8)
private val SteelDark = Color(0xFF475569)
private val HeroCape = Color(0xFF7C2D12)
private val HpGreen = Color(0xFF34D399)
private val HpRed = Color(0xFFF87171)
private val HpTrack = Color(0xFF111827)
private val GoldText = Color(0xFFFDE68A)
private val CyanGlow = Color(0xFF67E8F9)

private data class AreaPalette(
    val skyTop: Color, val skyBottom: Color, val ground: Color,
    val far: Color, val silhouette: Color, val accent: Color
)

private fun paletteFor(areaId: String, highContrast: Boolean): AreaPalette {
    if (highContrast) return AreaPalette(Color.Black, Color.Black, Color(0xFF1F2937), Color(0xFF374151), Color.White, Color.Yellow)
    return when (areaId) {
        "caves" -> AreaPalette(Color(0xFF0B0620), Color(0xFF312E81), Color(0xFF1F2937), Color(0xFF1E1B4B), Color(0xFF111827), Color(0xFF67E8F9))
        "ridge" -> AreaPalette(Color(0xFF2A0A02), Color(0xFF9A3412), Color(0xFF292524), Color(0xFF431407), Color(0xFF1C1917), Color(0xFFFBBF24))
        "citadel" -> AreaPalette(Color(0xFF020617), Color(0xFF334155), Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF020617), Color(0xFFA78BFA))
        else -> AreaPalette(Color(0xFF02120A), Color(0xFF166534), Color(0xFF14532D), Color(0xFF052E16), Color(0xFF04150B), Color(0xFF86EFAC))
    }
}

private enum class EnemyFamily { SLIME, GOBLIN, WOLF, WARDEN, GUARDIAN, FROST, DRAKE, SENTINEL }

private fun familyFor(enemy: Enemy): EnemyFamily = when {
    enemy.name.contains("Frost") -> EnemyFamily.FROST
    enemy.name.contains("Storm Drake") -> EnemyFamily.DRAKE
    enemy.name.contains("Sentinel") -> EnemyFamily.SENTINEL
    enemy.name.contains("Guardian") -> EnemyFamily.GUARDIAN
    enemy.name.contains("Slime") -> EnemyFamily.SLIME
    enemy.name.contains("Goblin") -> EnemyFamily.GOBLIN
    enemy.name.contains("Wolf") -> EnemyFamily.WOLF
    else -> EnemyFamily.WARDEN
}

// Deterministic pseudo-random in [0,1) from an integer seed — particles need
// no mutable pool and no per-frame allocation beyond draw calls.
private fun hash(seed: Int): Float {
    val x = sin(seed * 127.1 + 311.7) * 43758.5453
    return (x - kotlin.math.floor(x)).toFloat()
}

private enum class FxKind { SLASH, QUICK, FIREBALL, ROLL, GUARD, ENEMY_HIT, HEAL, MISS }
private data class FxState(val kind: FxKind, val amount: Int, val crit: Boolean, val id: Int)

private fun fxDuration(kind: FxKind): Int = when (kind) {
    FxKind.FIREBALL -> 850
    FxKind.ROLL -> 700
    FxKind.HEAL -> 950
    FxKind.GUARD -> 650
    else -> 600
}

// ---------------------------------------------------------------------------
// Battle scene
// ---------------------------------------------------------------------------

@Composable
fun BattleScene(state: GameState, modifier: Modifier = Modifier) {
    val area = WorldMap.areas.firstOrNull { it.id == state.currentArea } ?: WorldMap.areas.first()
    val palette = paletteFor(area.id, state.highContrast)
    val family = familyFor(state.enemy)
    val textMeasurer = rememberTextMeasurer()

    val transition = rememberInfiniteTransition(label = "battleClock")
    val time by transition.animateFloat(
        initialValue = 0f, targetValue = 3600f,
        animationSpec = infiniteRepeatable(tween(3_600_000, easing = LinearEasing), RepeatMode.Restart),
        label = "time"
    )

    // Smooth HP drain
    val heroFrac by animateFloatAsState(
        targetValue = if (state.hero.maxHp <= 0) 0f else (state.hero.hp.toFloat() / state.hero.maxHp).coerceIn(0f, 1f),
        animationSpec = tween(550, easing = FastOutSlowInEasing), label = "heroHp"
    )
    val enemyFrac by animateFloatAsState(
        targetValue = if (state.enemy.maxHp <= 0) 0f else (state.enemy.hp.toFloat() / state.enemy.maxHp).coerceIn(0f, 1f),
        animationSpec = tween(550, easing = FastOutSlowInEasing), label = "enemyHp"
    )

    // Combat effects, triggered by HP deltas + newest battle-log lines.
    var playerFx by remember { mutableStateOf<FxState?>(null) }
    var enemyFx by remember { mutableStateOf<FxState?>(null) }
    val playerFxAnim = remember { Animatable(1f) }
    val enemyFxAnim = remember { Animatable(1f) }
    var fxSeq by remember { mutableStateOf(0) }
    var prevHeroHp by remember { mutableStateOf(state.hero.hp) }
    var prevEnemyHp by remember { mutableStateOf(state.enemy.hp) }
    var prevEnemyKey by remember { mutableStateOf(state.enemy.name + state.enemy.maxHp) }

    LaunchedEffect(playerFx?.id) {
        val fx = playerFx ?: return@LaunchedEffect
        playerFxAnim.snapTo(0f); playerFxAnim.animateTo(1f, tween(fxDuration(fx.kind), easing = FastOutSlowInEasing))
    }
    LaunchedEffect(enemyFx?.id) {
        val fx = enemyFx ?: return@LaunchedEffect
        enemyFxAnim.snapTo(0f); enemyFxAnim.animateTo(1f, tween(fxDuration(fx.kind), easing = FastOutSlowInEasing))
    }

    LaunchedEffect(state.battleLog, state.hero.hp, state.enemy.hp, state.enemy.name) {
        val enemyKey = state.enemy.name + state.enemy.maxHp
        val newEncounter = enemyKey != prevEnemyKey || state.enemy.hp > prevEnemyHp
        if (newEncounter) {
            prevHeroHp = state.hero.hp; prevEnemyHp = state.enemy.hp; prevEnemyKey = enemyKey
            return@LaunchedEffect
        }
        val enemyDelta = prevEnemyHp - state.enemy.hp
        val heroDelta = prevHeroHp - state.hero.hp
        val recent = state.battleLog.takeLast(4).joinToString("\n")
        val crit = recent.contains("CRITICAL!")
        if (enemyDelta > 0) {
            fxSeq += 1
            playerFx = FxState(
                kind = when {
                    recent.contains("Fireburst deals") -> FxKind.FIREBALL
                    recent.contains("Quick Strike deals") -> FxKind.QUICK
                    else -> FxKind.SLASH
                },
                amount = enemyDelta, crit = crit, id = fxSeq
            )
        } else if (recent.contains("You roll clear")) {
            fxSeq += 1; playerFx = FxState(FxKind.ROLL, 0, false, fxSeq)
        } else if (recent.contains("raises their guard")) {
            fxSeq += 1; playerFx = FxState(FxKind.GUARD, 0, false, fxSeq)
        }
        if (heroDelta > 0) {
            fxSeq += 1; enemyFx = FxState(FxKind.ENEMY_HIT, heroDelta, false, fxSeq)
        } else if (heroDelta < 0) {
            fxSeq += 1; enemyFx = FxState(FxKind.HEAL, -heroDelta, false, fxSeq)
        } else if (recent.contains("EVADE!") || recent.contains("DODGE!")) {
            fxSeq += 1; enemyFx = FxState(FxKind.MISS, 0, false, fxSeq)
        }
        prevHeroHp = state.hero.hp; prevEnemyHp = state.enemy.hp; prevEnemyKey = enemyKey
    }

    // Boss intro banner
    val bossIntroAnim = remember { Animatable(1f) }
    var bossIntroKey by remember { mutableStateOf("") }
    LaunchedEffect(state.enemy.name, state.enemy.isBoss, state.playerActionCount, state.battleOver) {
        val key = state.enemy.name + state.enemy.maxHp
        if (state.enemy.isBoss && state.playerActionCount == 0 && !state.battleOver && key != bossIntroKey) {
            bossIntroKey = key
            bossIntroAnim.snapTo(0f); bossIntroAnim.animateTo(1f, tween(1600, easing = FastOutSlowInEasing))
        }
    }

    // Battle-end treatment
    val endAnim = remember { Animatable(0f) }
    LaunchedEffect(state.battleOver) {
        if (state.battleOver) { endAnim.snapTo(0f); endAnim.animateTo(1f, tween(1400, easing = FastOutSlowInEasing)) }
        else endAnim.snapTo(0f)
    }

    Canvas(modifier = modifier.fillMaxWidth().height(240.dp).clip(RoundedCornerShape(12.dp))) {
        val w = size.width
        val h = size.height
        val groundY = h * 0.80f
        val pFx = playerFx; val pProg = playerFxAnim.value
        val eFx = enemyFx; val eProg = enemyFxAnim.value

        // Screen shake on critical hits
        val shake = if (pFx != null && pFx.crit && pProg < 1f) (1f - pProg) * sin(pProg * 40f) * w * 0.008f else 0f

        translate(left = shake, top = 0f) {
            drawBackdrop(area.id, palette, groundY, time, state.highContrast)
            drawAmbientParticles(area.id, palette, groundY, time, state.highContrast)

            val bob = sin(time * 2.2).toFloat() * h * 0.010f
            val enemyBob = sin(time * 2.2 + PI).toFloat() * h * 0.010f

            // Lunge offsets from active effects
            fun lungeCurve(p: Float) = sin((p.coerceIn(0f, 1f) * PI)).toFloat()
            val heroLunge = when {
                pFx == null -> 0f
                pFx.kind == FxKind.SLASH || pFx.kind == FxKind.QUICK -> lungeCurve(pProg) * w * 0.10f
                pFx.kind == FxKind.FIREBALL -> lungeCurve(pProg) * w * 0.03f
                pFx.kind == FxKind.ROLL -> -lungeCurve(pProg) * w * 0.06f
                else -> 0f
            }
            val enemyLunge = if (eFx?.kind == FxKind.ENEMY_HIT) lungeCurve(eProg) * w * 0.10f else 0f

            val heroX = w * 0.25f + heroLunge
            val enemyScale = when {
                state.enemy.isBoss -> 1.45f
                state.enemy.name.contains("Elite") -> 1.25f
                else -> 1.0f
            }
            val enemyX = w * 0.75f - enemyLunge
            val unit = h * 0.011f

            val enemyDown = state.battleOver && state.victory
            val heroDown = state.battleOver && !state.victory
            val dissolve = if (enemyDown) endAnim.value else 0f

            // Ground shadows
            drawShadow(heroX, groundY, unit * 9f, state.highContrast)
            drawShadow(enemyX, groundY, unit * 10f * enemyScale, state.highContrast)

            // Enemy (dissolves on victory)
            if (dissolve < 1f) {
                drawEnemyRich(
                    family = family, cx = enemyX, groundY = groundY + enemyBob * 0.3f,
                    unit = unit * enemyScale, time = time,
                    flash = if (pFx != null && (pFx.kind == FxKind.SLASH || pFx.kind == FxKind.QUICK || pFx.kind == FxKind.FIREBALL)) impactFlash(pProg, pFx.kind) else 0f,
                    down = enemyDown, dissolve = dissolve,
                    burning = state.enemyBurnTurns > 0, isBoss = state.enemy.isBoss,
                    highContrast = state.highContrast
                )
            }
            if (dissolve > 0f) drawDissolveParticles(enemyX, groundY, unit * enemyScale, dissolve, time, state.highContrast)

            // Hero (roll ghosts + rotation during Evasive Roll)
            val rolling = pFx?.kind == FxKind.ROLL && pProg < 1f
            if (rolling) {
                for (g in 2 downTo 1) {
                    drawHeroRich(
                        cx = heroX - g * w * 0.035f, groundY = groundY, unit = unit, time = time,
                        flash = 0f, down = false, defending = false, roll = pProg,
                        ghostAlpha = 0.18f, highContrast = state.highContrast,
                        chilled = state.heroChillTurns > 0, shocked = state.heroShockTurns > 0
                    )
                }
            }
            drawHeroRich(
                cx = heroX, groundY = groundY + bob * 0.3f, unit = unit, time = time,
                flash = if (eFx?.kind == FxKind.ENEMY_HIT) impactFlash(eProg, FxKind.ENEMY_HIT) else 0f,
                down = heroDown, defending = state.defending && !state.battleOver,
                roll = if (rolling) pProg else 0f, ghostAlpha = 1f, highContrast = state.highContrast,
                chilled = state.heroChillTurns > 0, shocked = state.heroShockTurns > 0
            )

            // Combat effects
            if (pFx != null && pProg < 1f) {
                when (pFx.kind) {
                    FxKind.SLASH -> drawSlash(heroX, enemyX, groundY, unit, pProg, pFx.crit, state.highContrast)
                    FxKind.QUICK -> {
                        drawSpeedLines(heroX, groundY, unit, pProg)
                        drawSlash(heroX, enemyX, groundY, unit, (pProg * 1.4f).coerceAtMost(1f), false, state.highContrast)
                        if (pProg > 0.35f) drawSlash(heroX, enemyX, groundY, unit, ((pProg - 0.35f) * 1.4f).coerceAtMost(1f), pFx.crit, state.highContrast)
                    }
                    FxKind.FIREBALL -> drawFireball(heroX, enemyX, groundY, unit, pProg, time, state.highContrast)
                    FxKind.GUARD -> drawGuardBarrier(heroX, groundY, unit, pProg, time)
                    FxKind.ROLL -> Unit
                    else -> Unit
                }
                if ((pFx.kind == FxKind.SLASH || pFx.kind == FxKind.QUICK) && pProg > 0.35f) {
                    drawImpactBurst(enemyX, groundY - unit * 9f * enemyScale, unit, (pProg - 0.35f) / 0.65f, pFx.crit, EmberOrange)
                }
            }
            if (eFx != null && eProg < 1f) {
                when (eFx.kind) {
                    FxKind.ENEMY_HIT -> drawImpactBurst(heroX, groundY - unit * 10f, unit, eProg, false, HpRed)
                    FxKind.HEAL -> drawHealSparkles(heroX, groundY, unit, eProg, time)
                    FxKind.MISS -> Unit
                    else -> Unit
                }
            }

            // Floating damage / heal / miss numbers
            if (pFx != null && pFx.amount > 0 && pProg < 1f) {
                drawFloatText(textMeasurer, "-${pFx.amount}", enemyX, groundY - unit * 20f * enemyScale, pProg,
                    if (pFx.crit) GoldText else Color.White, if (pFx.crit) 24f else 18f)
            }
            if (eFx != null && eProg < 1f) {
                when (eFx.kind) {
                    FxKind.ENEMY_HIT -> drawFloatText(textMeasurer, "-${eFx.amount}", heroX, groundY - unit * 21f, eProg, HpRed, 18f)
                    FxKind.HEAL -> drawFloatText(textMeasurer, "+${eFx.amount}", heroX, groundY - unit * 21f, eProg, HpGreen, 18f)
                    FxKind.MISS -> drawFloatText(textMeasurer, "MISS", heroX, groundY - unit * 21f, eProg, CyanGlow, 16f)
                    else -> Unit
                }
            }

            // HP bars with smooth drain + ghost (recent-damage) segment
            drawHpBarRich(heroX, groundY - h * 0.56f, w * 0.21f, heroFrac,
                if (state.hero.maxHp <= 0) 0f else (state.hero.hp.toFloat() / state.hero.maxHp).coerceIn(0f, 1f), HpGreen, state.highContrast)
            drawHpBarRich(enemyX, groundY - h * 0.56f * enemyScale, w * 0.21f, enemyFrac,
                if (state.enemy.maxHp <= 0) 0f else (state.enemy.hp.toFloat() / state.enemy.maxHp).coerceIn(0f, 1f), HpRed, state.highContrast)

            // Victory celebration / defeat vignette
            if (state.battleOver && state.victory) drawVictoryConfetti(groundY, endAnim.value, time, state.highContrast)
            if (state.battleOver && !state.victory) drawDefeatVignette(endAnim.value)

            // Boss intro banner
            if (bossIntroAnim.value < 1f && state.enemy.isBoss) {
                drawBossBanner(textMeasurer, state.enemy.name, bossIntroAnim.value, state.highContrast)
            }
        }
    }
}

private fun impactFlash(p: Float, kind: FxKind): Float {
    val impactAt = if (kind == FxKind.FIREBALL) 0.55f else 0.35f
    if (p < impactAt) return 0f
    val q = (p - impactAt) / (1f - impactAt)
    return (1f - q).coerceIn(0f, 1f)
}

// ---------------------------------------------------------------------------
// Layered parallax backdrops + ambient particles
// ---------------------------------------------------------------------------

private fun DrawScope.drawBackdrop(areaId: String, p: AreaPalette, groundY: Float, time: Float, highContrast: Boolean) {
    val w = size.width
    val h = size.height
    if (highContrast) {
        drawRect(Color.Black, size = size)
    } else {
        drawRect(Brush.verticalGradient(listOf(p.skyTop, p.skyBottom)), size = Size(w, groundY))
    }
    val farShift = sin(time * 0.11).toFloat() * w * 0.006f
    val midShift = sin(time * 0.17 + 1.3).toFloat() * w * 0.010f

    when (areaId) {
        "caves" -> {
            // Far crystal silhouettes
            for (i in 0 until 6) {
                val bx = w * (0.04f + i * 0.18f) + farShift
                val tall = groundY * (0.35f + hash(i * 7 + 1) * 0.3f)
                val path = Path().apply {
                    moveTo(bx - w * 0.03f, groundY); lineTo(bx, groundY - tall); lineTo(bx + w * 0.03f, groundY); close()
                }
                drawPath(path, p.far)
            }
            // Mid glowing crystal clusters
            listOf(0.10f, 0.48f, 0.90f).forEachIndexed { i, fx ->
                val bx = w * fx + midShift
                val tall = groundY * (0.34f + i * 0.05f)
                val glow = 0.55f + 0.30f * sin(time * 1.4 + i * 2.1).toFloat()
                if (!highContrast) drawCircle(p.accent.copy(alpha = 0.14f * glow), radius = tall * 0.55f, center = Offset(bx, groundY - tall * 0.5f))
                val path = Path().apply {
                    moveTo(bx - 15f, groundY); lineTo(bx, groundY - tall); lineTo(bx + 15f, groundY); close()
                    moveTo(bx + 9f, groundY); lineTo(bx + 22f, groundY - tall * 0.6f); lineTo(bx + 32f, groundY); close()
                    moveTo(bx - 30f, groundY); lineTo(bx - 20f, groundY - tall * 0.45f); lineTo(bx - 12f, groundY); close()
                }
                if (highContrast) drawPath(path, Color.White, style = Stroke(2f)) else drawPath(path, p.accent.copy(alpha = 0.75f))
                drawLine(Color.White.copy(alpha = 0.5f * glow), Offset(bx, groundY - tall), Offset(bx - 4f, groundY - tall * 0.4f), strokeWidth = 1.6f)
            }
            // Stalactites
            for (i in 0 until 7) {
                val bx = w * (0.03f + i * 0.15f)
                val len = groundY * (0.10f + hash(i * 13 + 5) * 0.14f)
                val path = Path().apply {
                    moveTo(bx - 9f, 0f); lineTo(bx + 9f, 0f); lineTo(bx, len); close()
                }
                drawPath(path, p.silhouette)
            }
        }
        "ridge" -> {
            // Far volcano with smoke
            val vx = w * 0.50f + farShift
            val volcano = Path().apply {
                moveTo(vx - w * 0.20f, groundY); lineTo(vx - w * 0.03f, groundY * 0.30f)
                lineTo(vx + w * 0.03f, groundY * 0.30f); lineTo(vx + w * 0.20f, groundY); close()
            }
            drawPath(volcano, p.far)
            val craterGlow = 0.6f + 0.4f * sin(time * 2.0).toFloat()
            drawCircle(EmberOrange.copy(alpha = 0.85f * craterGlow), radius = 6f, center = Offset(vx, groundY * 0.31f))
            if (!highContrast) {
                for (i in 0 until 4) {
                    val ph = ((time * 0.12f + i * 0.25f) % 1f)
                    drawCircle(Color(0xFF78716C).copy(alpha = 0.30f * (1f - ph)), radius = 6f + ph * 16f,
                        center = Offset(vx + sin(ph * 5f + i).toFloat() * 8f, groundY * 0.30f - ph * groundY * 0.22f))
                }
            }
            // Lava rivulet
            drawLine(EmberOrange.copy(alpha = 0.8f), Offset(vx, groundY * 0.32f), Offset(vx + w * 0.05f, groundY * 0.62f), strokeWidth = 3f, cap = StrokeCap.Round)
            // Mid rock spires
            listOf(0.06f, 0.24f, 0.78f, 0.94f).forEachIndexed { i, fx ->
                val bx = w * fx + midShift
                val tall = groundY * (0.30f + hash(i * 11 + 3) * 0.22f)
                val path = Path().apply {
                    moveTo(bx - 16f, groundY); lineTo(bx - 4f, groundY - tall); lineTo(bx + 8f, groundY - tall * 0.7f); lineTo(bx + 16f, groundY); close()
                }
                if (highContrast) drawPath(path, Color.White, style = Stroke(2f)) else drawPath(path, p.silhouette)
            }
        }
        "citadel" -> {
            // Moon + far towers
            if (!highContrast) {
                drawCircle(Color(0xFFE2E8F0).copy(alpha = 0.9f), radius = h * 0.055f, center = Offset(w * 0.82f + farShift, groundY * 0.20f))
                drawCircle(p.skyTop.copy(alpha = 0.55f), radius = h * 0.048f, center = Offset(w * 0.845f + farShift, groundY * 0.185f))
            }
            listOf(0.02f to 0.42f, 0.30f to 0.30f, 0.62f to 0.36f, 0.90f to 0.48f).forEach { (fx, fh) ->
                val tw = w * 0.09f; val th = groundY * fh; val left = w * fx + farShift
                drawRect(p.far, Offset(left, groundY - th), Size(tw, th))
                drawRect(p.far, Offset(left - 3f, groundY - th - 6f), Size(tw + 6f, 8f))
            }
            // Mid broken wall + banners
            val wallY = groundY * 0.62f
            drawRect(p.silhouette, Offset(w * 0.34f + midShift, wallY), Size(w * 0.32f, groundY - wallY))
            for (i in 0 until 5) {
                val bx = w * (0.36f + i * 0.065f) + midShift
                drawRect(p.silhouette, Offset(bx, wallY - 8f), Size(w * 0.03f, 8f))
            }
            val bannerWave = sin(time * 1.8).toFloat() * 3f
            val banner = Path().apply {
                moveTo(w * 0.50f + midShift, wallY + 4f)
                lineTo(w * 0.54f + midShift + bannerWave, wallY + 10f)
                lineTo(w * 0.54f + midShift, wallY + 26f)
                lineTo(w * 0.50f + midShift, wallY + 20f)
                close()
            }
            drawPath(banner, if (highContrast) Color.Yellow else Color(0xFF7C3AED))
            // Side towers with lit windows
            listOf(0.06f to 0.58f, 0.88f to 0.66f).forEach { (fx, fh) ->
                val tw = w * 0.10f; val th = groundY * fh; val left = w * fx + midShift
                if (highContrast) drawRect(Color.White, Offset(left, groundY - th), Size(tw, th), style = Stroke(2f))
                else drawRect(p.silhouette, Offset(left, groundY - th), Size(tw, th))
                val flicker = 0.7f + 0.3f * sin(time * 3.1 + fx * 20f).toFloat()
                drawRect(Color(0xFFFBBF24).copy(alpha = flicker), Offset(left + tw * 0.35f, groundY - th * 0.72f), Size(tw * 0.3f, th * 0.13f))
                drawLine(p.accent, Offset(left + tw / 2f, groundY - th), Offset(left + tw / 2f, groundY - th - 12f), strokeWidth = 2f)
            }
        }
        else -> {
            // Glade: far tree line
            for (i in 0 until 8) {
                val bx = w * (0.02f + i * 0.13f) + farShift
                val th = groundY * (0.34f + hash(i * 17 + 2) * 0.22f)
                val path = Path().apply {
                    moveTo(bx - 20f, groundY); lineTo(bx, groundY - th); lineTo(bx + 20f, groundY); close()
                }
                drawPath(path, p.far)
            }
            // Mid trees with canopies
            listOf(0.08f, 0.50f, 0.93f).forEachIndexed { i, fx ->
                val bx = w * fx + midShift
                val th = groundY * (0.44f + i * 0.04f)
                drawLine(p.silhouette, Offset(bx, groundY), Offset(bx, groundY - th * 0.55f), strokeWidth = 7f, cap = StrokeCap.Round)
                val canopy = Path().apply {
                    moveTo(bx - 26f, groundY - th * 0.45f); lineTo(bx, groundY - th); lineTo(bx + 26f, groundY - th * 0.45f); close()
                    moveTo(bx - 18f, groundY - th * 0.62f); lineTo(bx, groundY - th * 1.08f); lineTo(bx + 18f, groundY - th * 0.62f); close()
                }
                if (highContrast) drawPath(canopy, Color.White, style = Stroke(2f)) else drawPath(canopy, p.silhouette)
                if (!highContrast) drawCircle(p.accent.copy(alpha = 0.20f), radius = 10f, center = Offset(bx - 6f, groundY - th * 0.72f))
            }
            // Sun/moon glow
            if (!highContrast) drawCircle(Color(0xFFFDE68A).copy(alpha = 0.20f), radius = h * 0.10f, center = Offset(w * 0.16f, groundY * 0.18f))
        }
    }

    // Ground + foreground detail
    if (highContrast) drawRect(Color(0xFF1F2937), Offset(0f, groundY), Size(w, h - groundY))
    else drawRect(Brush.verticalGradient(listOf(p.ground, p.silhouette)), Offset(0f, groundY), Size(w, h - groundY))
    drawLine(p.accent, Offset(0f, groundY), Offset(w, groundY), strokeWidth = 2f)
    when (areaId) {
        "caves" -> for (i in 0 until 9) {
            val bx = w * (0.05f + i * 0.11f)
            val s = 4f + hash(i * 19 + 4) * 7f
            val path = Path().apply { moveTo(bx - s, groundY + 6f); lineTo(bx, groundY + 6f - s * 1.6f); lineTo(bx + s, groundY + 6f); close() }
            drawPath(path, p.accent.copy(alpha = 0.55f))
        }
        "ridge" -> for (i in 0 until 6) {
            val bx = w * (0.08f + i * 0.16f)
            val glow = 0.5f + 0.5f * sin(time * 2.4 + i * 1.7).toFloat()
            drawLine(EmberOrange.copy(alpha = 0.35f + 0.4f * glow), Offset(bx, groundY + 8f), Offset(bx + 14f, groundY + 12f), strokeWidth = 2f, cap = StrokeCap.Round)
            drawLine(EmberOrange.copy(alpha = 0.3f + 0.35f * glow), Offset(bx + 6f, groundY + 11f), Offset(bx + 12f, groundY + 16f), strokeWidth = 1.6f, cap = StrokeCap.Round)
        }
        "citadel" -> for (i in 0 until 8) {
            val bx = w * (0.04f + i * 0.12f)
            val s = 5f + hash(i * 23 + 6) * 8f
            val path = Path().apply { moveTo(bx - s, groundY + 8f); lineTo(bx, groundY + 8f - s); lineTo(bx + s, groundY + 8f); close() }
            drawPath(path, p.far)
        }
        else -> for (i in 0 until 14) {
            val bx = w * (0.03f + i * 0.07f)
            val sway = sin(time * 1.6 + i * 1.3).toFloat() * 2f
            drawLine(p.accent.copy(alpha = 0.7f), Offset(bx, groundY + 7f), Offset(bx + sway, groundY - 2f), strokeWidth = 1.6f, cap = StrokeCap.Round)
            if (i % 4 == 1) drawCircle(Color(0xFFF9A8D4).copy(alpha = 0.85f), radius = 2.2f, center = Offset(bx + sway, groundY - 3f))
        }
    }
}

private fun DrawScope.drawAmbientParticles(areaId: String, p: AreaPalette, groundY: Float, time: Float, highContrast: Boolean) {
    val w = size.width
    val count = if (highContrast) 18 else 42
    for (i in 0 until count) {
        val seed = i * 31 + 7
        val speed = 0.02f + hash(seed) * 0.05f
        val phase = (hash(seed + 1) + time * speed) % 1f
        val drift = sin(time * (0.6f + hash(seed + 2)) + i).toFloat() * w * 0.012f
        val x = w * hash(seed + 3) + drift
        when (areaId) {
            "caves" -> {
                val y = groundY * (1f - phase)
                val tw = 0.35f + 0.65f * abs(sin(time * 2f + i * 1.7).toFloat())
                drawCircle(p.accent.copy(alpha = 0.55f * tw), radius = 1.6f + hash(seed + 4) * 1.6f, center = Offset(x, y))
            }
            "ridge" -> {
                val y = groundY * (1f - phase)
                val flick = 0.5f + 0.5f * sin(time * 6f + i * 2.3).toFloat()
                drawCircle(EmberOrange.copy(alpha = 0.75f * flick), radius = 1.4f + hash(seed + 4) * 1.8f, center = Offset(x, y))
            }
            "citadel" -> {
                if (i % 3 == 0) {
                    val tw = 0.3f + 0.7f * abs(sin(time * 1.5f + i * 2.9).toFloat())
                    drawCircle(Color.White.copy(alpha = 0.7f * tw), radius = 1.3f, center = Offset(x, groundY * hash(seed + 5) * 0.5f))
                } else {
                    val y = groundY * phase
                    drawCircle(Color(0xFFE2E8F0).copy(alpha = 0.55f), radius = 1.5f + hash(seed + 4), center = Offset(x, y))
                }
            }
            else -> {
                val y = groundY * phase
                val rot = time * (40f + hash(seed + 6) * 60f) + i * 37f
                rotate(rot, Offset(x, y)) {
                    drawOval(
                        if (highContrast) Color.White else if (i % 3 == 0) Color(0xFFFBBF24).copy(alpha = 0.8f) else Color(0xFF86EFAC).copy(alpha = 0.75f),
                        Offset(x - 3f, y - 1.6f), Size(6f, 3.2f)
                    )
                }
            }
        }
    }
}

private fun DrawScope.drawShadow(cx: Float, groundY: Float, width: Float, highContrast: Boolean) {
    drawOval(Color.Black.copy(alpha = if (highContrast) 0.5f else 0.35f), Offset(cx - width / 2f, groundY - 3f), Size(width, 7f))
}

private fun DrawScope.drawHpBarRich(cx: Float, top: Float, width: Float, animFrac: Float, trueFrac: Float, color: Color, highContrast: Boolean) {
    val barH = 8f
    val left = cx - width / 2f
    drawRoundRect(HpTrack, Offset(left - 1.5f, top - 1.5f), Size(width + 3f, barH + 3f), CornerRadius(4f, 4f))
    if (highContrast) drawRoundRect(Color.White, Offset(left - 1.5f, top - 1.5f), Size(width + 3f, barH + 3f), CornerRadius(4f, 4f), style = Stroke(1.2f))
    // Ghost segment: shows where HP is draining from
    if (animFrac > trueFrac) {
        drawRoundRect(Color.White.copy(alpha = 0.45f), Offset(left + width * trueFrac, top), Size(width * (animFrac - trueFrac), barH), CornerRadius(3f, 3f))
    }
    drawRoundRect(color, Offset(left, top), Size(width * trueFrac, barH), CornerRadius(3f, 3f))
    // Segment ticks
    for (i in 1 until 5) {
        drawLine(Color.Black.copy(alpha = 0.35f), Offset(left + width * i / 5f, top), Offset(left + width * i / 5f, top + barH), strokeWidth = 1f)
    }
    drawLine(Color.White.copy(alpha = 0.35f), Offset(left + 2f, top + 1.5f), Offset(left + width * trueFrac - 2f, top + 1.5f), strokeWidth = 1.4f)
}

private fun DrawScope.drawFloatText(
    measurer: androidx.compose.ui.text.TextMeasurer, text: String, cx: Float, baseY: Float,
    progress: Float, color: Color, sizeSp: Float
) {
    val rise = progress * 46f
    val alpha = when {
        progress < 0.12f -> progress / 0.12f
        progress > 0.7f -> (1f - (progress - 0.7f) / 0.3f).coerceIn(0f, 1f)
        else -> 1f
    }
    val style = TextStyle(
        color = color.copy(alpha = alpha), fontSize = sizeSp.sp, fontWeight = FontWeight.Black,
        shadow = Shadow(Color.Black.copy(alpha = alpha * 0.8f), Offset(2f, 2f), 3f)
    )
    val layout = measurer.measure(text, style)
    drawText(layout, topLeft = Offset(cx - layout.size.width / 2f, baseY - rise))
}

// ---------------------------------------------------------------------------
// Characters
// ---------------------------------------------------------------------------

private fun DrawScope.drawHeroRich(
    cx: Float, groundY: Float, unit: Float, time: Float, flash: Float, down: Boolean,
    defending: Boolean, roll: Float, ghostAlpha: Float, highContrast: Boolean,
    chilled: Boolean, shocked: Boolean
) {
    val u = unit
    val sink = if (down) u * 6f else 0f
    val alpha = (if (down) 0.55f else 1f) * ghostAlpha
    val breathe = sin(time * 2.2).toFloat() * u * 0.25f
    val rollAngle = if (roll > 0f && roll < 1f) -roll * 360f else 0f
    translate(left = cx, top = groundY + sink) {
        rotate(rollAngle, Offset(0f, -u * 8f)) {
            // Cape with wave
            val wave = sin(time * 3.0).toFloat() * u * 1.1f
            val cape = Path().apply {
                moveTo(-u * 2.6f, -u * 14f)
                quadraticTo(-u * 7.5f + wave, -u * 8f, -u * 6.5f + wave, -u * 1.5f)
                quadraticTo(-u * 4f, -u * 3.2f, -u * 1.8f, -u * 2f)
                close()
            }
            drawPath(cape, HeroCape.copy(alpha = alpha))
            drawPath(cape, EmberDeep.copy(alpha = alpha * 0.5f), style = Stroke(width = u * 0.4f))
            // Legs
            drawLine(SteelDark.copy(alpha = alpha), Offset(-u * 1.5f, -u * 6f), Offset(-u * 2f, 0f), strokeWidth = u * 1.6f, cap = StrokeCap.Round)
            drawLine(SteelDark.copy(alpha = alpha), Offset(u * 1.5f, -u * 6f), Offset(u * 2.5f, 0f), strokeWidth = u * 1.6f, cap = StrokeCap.Round)
            drawLine(Steel.copy(alpha = alpha), Offset(-u * 2.6f, -u * 0.4f), Offset(-u * 1.2f, -u * 0.4f), strokeWidth = u * 0.9f, cap = StrokeCap.Round)
            drawLine(Steel.copy(alpha = alpha), Offset(u * 1.8f, -u * 0.4f), Offset(u * 3.4f, -u * 0.4f), strokeWidth = u * 0.9f, cap = StrokeCap.Round)
            // Body armor with gradient shading
            val bodyTop = -u * 14f + breathe
            drawRoundRect(
                Brush.verticalGradient(listOf(Color(0xFFCBD5E1).copy(alpha = alpha), Steel.copy(alpha = alpha), SteelDark.copy(alpha = alpha))),
                Offset(-u * 3.4f, bodyTop), Size(u * 6.8f, u * 8.5f), CornerRadius(u * 1.6f, u * 1.6f)
            )
            drawLine(Color.White.copy(alpha = alpha * 0.5f), Offset(-u * 2.2f, bodyTop + u * 1f), Offset(-u * 2.2f, bodyTop + u * 7f), strokeWidth = u * 0.5f)
            drawRoundRect(SteelDark.copy(alpha = alpha), Offset(-u * 3.4f, -u * 8f), Size(u * 6.8f, u * 1.2f), CornerRadius(u * 0.6f, u * 0.6f))
            // Ember emblem with pulse
            val pulse = 0.75f + 0.25f * sin(time * 3.4).toFloat()
            drawCircle(EmberOrange.copy(alpha = alpha * 0.35f * pulse), radius = u * 2.2f, center = Offset(0f, bodyTop + u * 3f))
            drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 1.3f, center = Offset(0f, bodyTop + u * 3f))
            drawCircle(GoldText.copy(alpha = alpha), radius = u * 0.55f, center = Offset(0f, bodyTop + u * 3f))
            // Helmet + plume
            drawCircle(Brush.radialGradient(listOf(Color(0xFFE2E8F0).copy(alpha = alpha), Steel.copy(alpha = alpha))), radius = u * 2.6f, center = Offset(0f, -u * 16.5f + breathe))
            drawRect(SteelDark.copy(alpha = alpha), Offset(-u * 2.6f, -u * 16.8f + breathe), Size(u * 5.2f, u * 1.1f))
            val plumeWave = sin(time * 3.6).toFloat() * u * 0.5f
            val plume = Path().apply {
                moveTo(-u * 0.5f, -u * 19f + breathe)
                quadraticTo(-u * 3.5f + plumeWave, -u * 21.5f + breathe, -u * 4.8f + plumeWave, -u * 17.8f + breathe)
                lineTo(-u * 1f, -u * 18.2f + breathe); close()
            }
            drawPath(plume, EmberOrange.copy(alpha = alpha))
            drawLine(Color.Black.copy(alpha = alpha), Offset(u * 0.4f, -u * 16.2f + breathe), Offset(u * 2.2f, -u * 16.2f + breathe), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
            // Shield (front) with gradient + boss
            drawRoundRect(
                Brush.linearGradient(listOf(Color(0xFFCBD5E1).copy(alpha = alpha), SteelDark.copy(alpha = alpha))),
                Offset(u * 2.6f, -u * 13.5f), Size(u * 3.4f, u * 6.5f), CornerRadius(u * 1.2f, u * 1.2f)
            )
            drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 0.9f, center = Offset(u * 4.3f, -u * 10.2f))
            drawCircle(GoldText.copy(alpha = alpha), radius = u * 0.4f, center = Offset(u * 4.3f, -u * 10.2f))
            if (defending) {
                val shimmer = 0.45f + 0.35f * sin(time * 5f).toFloat()
                drawRoundRect(CyanGlow.copy(alpha = shimmer), Offset(u * 2.2f, -u * 14.5f), Size(u * 4.4f, u * 8.5f), CornerRadius(u * 1.6f, u * 1.6f), style = Stroke(width = u * 0.5f))
                drawArc(CyanGlow.copy(alpha = shimmer * 0.7f), -70f, 140f, false, Offset(-u * 2f, -u * 17f), Size(u * 13f, u * 17f), style = Stroke(width = u * 0.7f, cap = StrokeCap.Round))
            }
            // Sword arm raised, glowing blade
            drawLine(Steel.copy(alpha = alpha), Offset(u * 3f, -u * 13f), Offset(u * 6f, -u * 16f), strokeWidth = u * 1.5f, cap = StrokeCap.Round)
            drawLine(EmberOrange.copy(alpha = alpha * 0.30f * pulse), Offset(u * 6f, -u * 16f), Offset(u * 10.5f, -u * 20.5f), strokeWidth = u * 2.0f, cap = StrokeCap.Round)
            drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(u * 6f, -u * 16f), Offset(u * 10.5f, -u * 20.5f), strokeWidth = u * 0.9f, cap = StrokeCap.Round)
            drawLine(EmberOrange.copy(alpha = alpha), Offset(u * 6f, -u * 16f), Offset(u * 10.5f, -u * 20.5f), strokeWidth = u * 0.35f, cap = StrokeCap.Round)
            drawLine(EmberDeep.copy(alpha = alpha), Offset(u * 5.2f, -u * 15f), Offset(u * 6.8f, -u * 17f), strokeWidth = u * 0.8f, cap = StrokeCap.Round)
            drawCircle(EmberDeep.copy(alpha = alpha), radius = u * 0.55f, center = Offset(u * 5.6f, -u * 15.4f))
            // Status tints
            if (chilled) drawCircle(Color(0xFF38BDF8).copy(alpha = 0.25f * alpha), radius = u * 9f, center = Offset(0f, -u * 10f))
            if (shocked && sin(time * 14f) > 0.2f) {
                drawLine(GoldText.copy(alpha = 0.85f * alpha), Offset(-u * 4f, -u * 15f), Offset(-u * 5.4f, -u * 11f), strokeWidth = u * 0.5f, cap = StrokeCap.Round)
                drawLine(GoldText.copy(alpha = 0.85f * alpha), Offset(u * 4.6f, -u * 13f), Offset(u * 6f, -u * 9.4f), strokeWidth = u * 0.5f, cap = StrokeCap.Round)
            }
            if (flash > 0f) drawCircle(Color.White.copy(alpha = flash * 0.55f), radius = u * 11f, center = Offset(0f, -u * 10f))
            if (highContrast) drawCircle(Color.White, radius = u * 12f, center = Offset(0f, -u * 10f), style = Stroke(width = 1.5f))
        }
    }
}

private fun DrawScope.drawEnemyRich(
    family: EnemyFamily, cx: Float, groundY: Float, unit: Float, time: Float, flash: Float,
    down: Boolean, dissolve: Float, burning: Boolean, isBoss: Boolean, highContrast: Boolean
) {
    val u = unit
    val sink = if (down) u * 5f else 0f
    val alpha = (if (down) 0.5f else 1f) * (1f - dissolve * 0.7f)
    translate(left = cx, top = groundY + sink) {
        when (family) {
            EnemyFamily.SLIME -> {
                val squash = 1f + sin(time * 3.2).toFloat() * 0.10f
                scale(scaleX = 2f - squash, scaleY = squash, pivot = Offset(0f, 0f)) {
                    val body = Path().apply {
                        moveTo(-u * 6f, 0f)
                        cubicTo(-u * 6f, -u * 8f, -u * 3f, -u * 11f, 0f, -u * 11f)
                        cubicTo(u * 3f, -u * 11f, u * 6f, -u * 8f, u * 6f, 0f)
                        close()
                    }
                    drawPath(body, Brush.verticalGradient(listOf(Color(0xFF86EFAC).copy(alpha = 0.9f * alpha), Color(0xFF22C55E).copy(alpha = 0.85f * alpha))))
                    drawCircle(Color.White.copy(alpha = 0.4f * alpha), radius = u * 1.6f, center = Offset(-u * 2.4f, -u * 7.5f))
                    // Inner bubbles rising
                    for (i in 0 until 3) {
                        val ph = (time * 0.25f + i * 0.33f) % 1f
                        drawCircle(Color.White.copy(alpha = 0.35f * alpha * (1f - ph)), radius = u * (0.5f + hash(i * 3) * 0.5f),
                            center = Offset(-u * 2f + i * u * 2f, -u * 1.5f - ph * u * 6f))
                    }
                    drawCircle(Color(0xFF14532D).copy(alpha = alpha), radius = u * 0.85f, center = Offset(-u * 2f, -u * 5f))
                    drawCircle(Color(0xFF14532D).copy(alpha = alpha), radius = u * 0.85f, center = Offset(u * 1.6f, -u * 5f))
                    drawCircle(Color.White.copy(alpha = alpha), radius = u * 0.3f, center = Offset(-u * 2.3f, -u * 5.3f))
                    drawCircle(Color.White.copy(alpha = alpha), radius = u * 0.3f, center = Offset(u * 1.3f, -u * 5.3f))
                    drawArc(Color(0xFF14532D).copy(alpha = alpha), 20f, 140f, false, Offset(-u * 1.6f, -u * 4.4f), Size(u * 3.2f, u * 2.4f), style = Stroke(width = u * 0.5f, cap = StrokeCap.Round))
                    drawCircle(Color(0xFFF9A8D4).copy(alpha = 0.5f * alpha), radius = u * 0.9f, center = Offset(-u * 3.6f, -u * 3.6f))
                    drawCircle(Color(0xFFF9A8D4).copy(alpha = 0.5f * alpha), radius = u * 0.9f, center = Offset(u * 3.2f, -u * 3.6f))
                }
            }
            EnemyFamily.GOBLIN -> {
                val earWiggle = sin(time * 4.2).toFloat() * u * 0.5f
                val earL = Path().apply { moveTo(-u * 2f, -u * 13f); lineTo(-u * 7f, -u * 15f + earWiggle); lineTo(-u * 2.4f, -u * 11f); close() }
                val earR = Path().apply { moveTo(u * 2f, -u * 13f); lineTo(u * 7f, -u * 15f - earWiggle); lineTo(u * 2.4f, -u * 11f); close() }
                drawPath(earL, Color(0xFF65A30D).copy(alpha = alpha)); drawPath(earR, Color(0xFF65A30D).copy(alpha = alpha))
                drawRoundRect(Brush.verticalGradient(listOf(Color(0xFF4D7C0F).copy(alpha = alpha), Color(0xFF3F6212).copy(alpha = alpha))), Offset(-u * 3f, -u * 10f), Size(u * 6f, u * 6f), CornerRadius(u * 1.4f, u * 1.4f))
                drawLine(Color(0xFF78350F).copy(alpha = alpha), Offset(-u * 3f, -u * 6.4f), Offset(u * 3f, -u * 6.4f), strokeWidth = u * 0.8f)
                drawCircle(Color(0xFFFBBF24).copy(alpha = alpha), radius = u * 0.6f, center = Offset(0f, -u * 6.4f))
                drawCircle(Color(0xFF84CC16).copy(alpha = alpha), radius = u * 2.8f, center = Offset(0f, -u * 12.5f))
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 0.55f, center = Offset(-u * 1.2f, -u * 12.8f))
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 0.55f, center = Offset(u * 1.2f, -u * 12.8f))
                drawCircle(Color.Black.copy(alpha = alpha), radius = u * 0.25f, center = Offset(-u * 1.3f, -u * 12.8f))
                drawCircle(Color.Black.copy(alpha = alpha), radius = u * 0.25f, center = Offset(u * 1.1f, -u * 12.8f))
                drawArc(Color(0xFF365314).copy(alpha = alpha), 15f, 150f, false, Offset(-u * 1.4f, -u * 11.6f), Size(u * 2.8f, u * 1.8f), style = Stroke(width = u * 0.45f, cap = StrokeCap.Round))
                drawLine(Color(0xFF365314).copy(alpha = alpha), Offset(-u * 1.5f, -u * 4f), Offset(-u * 2f, 0f), strokeWidth = u * 1.4f, cap = StrokeCap.Round)
                drawLine(Color(0xFF365314).copy(alpha = alpha), Offset(u * 1.5f, -u * 4f), Offset(u * 2f, 0f), strokeWidth = u * 1.4f, cap = StrokeCap.Round)
                // Dagger toward hero with periodic glint
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 3f, -u * 8f), Offset(-u * 7f, -u * 10f), strokeWidth = u * 0.8f, cap = StrokeCap.Round)
                drawLine(Color(0xFF78350F).copy(alpha = alpha), Offset(-u * 2.4f, -u * 7.4f), Offset(-u * 3.6f, -u * 8.6f), strokeWidth = u * 0.9f, cap = StrokeCap.Round)
                val glint = (sin(time * 1.3) > 0.92f)
                if (glint) {
                    val gx = -u * 6.2f; val gy = -u * 9.6f
                    drawLine(Color.White, Offset(gx - u * 1.2f, gy), Offset(gx + u * 1.2f, gy), strokeWidth = u * 0.35f)
                    drawLine(Color.White, Offset(gx, gy - u * 1.2f), Offset(gx, gy + u * 1.2f), strokeWidth = u * 0.35f)
                }
            }
            EnemyFamily.WOLF -> {
                val fur = Color(0xFF44403C).copy(alpha = alpha)
                val furLight = Color(0xFF78716C).copy(alpha = alpha)
                drawRoundRect(Brush.verticalGradient(listOf(furLight, fur)), Offset(-u * 6f, -u * 8.5f), Size(u * 11f, u * 4.6f), CornerRadius(u * 2.2f, u * 2.2f))
                val head = Path().apply {
                    moveTo(-u * 5f, -u * 9f); lineTo(-u * 9.5f, -u * 7f); lineTo(-u * 9f, -u * 5.4f); lineTo(-u * 5f, -u * 5.6f); close()
                }
                drawPath(head, fur)
                val ear = Path().apply { moveTo(-u * 6f, -u * 9f); lineTo(-u * 5.4f, -u * 11.4f); lineTo(-u * 4.2f, -u * 9.2f); close() }
                drawPath(ear, fur)
                drawCircle(Color.Black.copy(alpha = alpha), radius = u * 0.5f, center = Offset(-u * 9.2f, -u * 6.6f))
                drawLine(Color.White.copy(alpha = alpha), Offset(-u * 8.6f, -u * 5.6f), Offset(-u * 8.4f, -u * 4.6f), strokeWidth = u * 0.4f, cap = StrokeCap.Round)
                drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 0.55f, center = Offset(-u * 6.8f, -u * 7.6f))
                // Flowing ember mane (flickering layered flames)
                for (layer in 0..1) {
                    val flick = sin(time * (5f + layer * 2f) + layer * 1.7).toFloat() * u * 0.5f
                    val mane = Path().apply {
                        moveTo(-u * 4.8f, -u * (10.8f - layer * 0.8f))
                        quadraticTo(-u * 2.2f + flick, -u * 8.6f, -u * 4.4f, -u * 6.2f)
                        quadraticTo(-u * 3.4f, -u * 8.4f, -u * 4.8f, -u * (10.8f - layer * 0.8f))
                        close()
                    }
                    drawPath(mane, if (layer == 0) EmberOrange.copy(alpha = alpha * 0.85f) else GoldText.copy(alpha = alpha * 0.8f))
                }
                val tailFlick = sin(time * 6f).toFloat() * u * 0.6f
                val tail = Path().apply {
                    moveTo(u * 5f, -u * 8f); quadraticTo(u * 8.5f, -u * 10.5f + tailFlick, u * 8f, -u * 6.4f); quadraticTo(u * 6.6f, -u * 7.4f, u * 5f, -u * 6.8f); close()
                }
                drawPath(tail, EmberOrange.copy(alpha = alpha))
                // Back flame ridge
                for (i in 0 until 3) {
                    val fx = -1f + i * 2.2f
                    val fh = 1.6f + 0.5f * sin(time * 5.5f + i * 1.9).toFloat()
                    val flame = Path().apply {
                        moveTo(u * fx, -u * 8.4f); quadraticTo(u * (fx - 0.7f), -u * (8.4f + fh), u * (fx + 0.3f), -u * (9.6f + fh))
                        quadraticTo(u * (fx + 0.9f), -u * (8.4f + fh * 0.7f), u * (fx + 1f), -u * 8.4f); close()
                    }
                    drawPath(flame, EmberOrange.copy(alpha = alpha * 0.8f))
                }
                listOf(-4.4f, -2.6f, 2.8f, 4.4f).forEach { lx ->
                    drawLine(fur, Offset(u * lx, -u * 4.2f), Offset(u * lx, 0f), strokeWidth = u * 1.2f, cap = StrokeCap.Round)
                }
            }
            EnemyFamily.WARDEN, EnemyFamily.GUARDIAN -> {
                val armor = Color(0xFF1E293B).copy(alpha = alpha)
                val trim = if (family == EnemyFamily.GUARDIAN) Color(0xFFFBBF24) else Color(0xFFA78BFA)
                if (family == EnemyFamily.GUARDIAN && !down) {
                    // Rotating aura ring
                    val rot = (time * 24f) % 360f
                    rotate(rot, Offset(0f, -u * 10f)) {
                        drawArc(trim.copy(alpha = 0.35f * alpha), 0f, 70f, false, Offset(-u * 11f, -u * 21f), Size(u * 22f, u * 22f), style = Stroke(width = u * 0.5f, cap = StrokeCap.Round))
                        drawArc(trim.copy(alpha = 0.35f * alpha), 180f, 70f, false, Offset(-u * 11f, -u * 21f), Size(u * 22f, u * 22f), style = Stroke(width = u * 0.5f, cap = StrokeCap.Round))
                    }
                }
                drawLine(armor, Offset(-u * 1.6f, -u * 6.5f), Offset(-u * 2.2f, 0f), strokeWidth = u * 1.8f, cap = StrokeCap.Round)
                drawLine(armor, Offset(u * 1.6f, -u * 6.5f), Offset(u * 2.2f, 0f), strokeWidth = u * 1.8f, cap = StrokeCap.Round)
                drawRoundRect(Brush.verticalGradient(listOf(Color(0xFF334155).copy(alpha = alpha), armor)), Offset(-u * 3.8f, -u * 15f), Size(u * 7.6f, u * 9f), CornerRadius(u * 1.4f, u * 1.4f))
                drawRoundRect(trim.copy(alpha = alpha), Offset(-u * 3.8f, -u * 15f), Size(u * 7.6f, u * 1.2f), CornerRadius(u * 0.6f, u * 0.6f))
                // Pulsing crystal core
                val corePulse = 0.8f + 0.2f * sin(time * 3.8).toFloat()
                drawCircle(trim.copy(alpha = 0.30f * alpha * corePulse), radius = u * 3.4f, center = Offset(0f, -u * 10.5f))
                val core = Path().apply {
                    moveTo(0f, -u * 13f); lineTo(u * 1.6f * corePulse, -u * 10.5f); lineTo(0f, -u * 8f); lineTo(-u * 1.6f * corePulse, -u * 10.5f); close()
                }
                drawPath(core, trim.copy(alpha = alpha))
                drawCircle(Color.White.copy(alpha = alpha * 0.8f), radius = u * 0.5f, center = Offset(0f, -u * 10.5f))
                drawCircle(armor, radius = u * 2.7f, center = Offset(0f, -u * 17.5f))
                val hornL = Path().apply { moveTo(-u * 2.2f, -u * 19.4f); quadraticTo(-u * 5f, -u * 20.5f, -u * 5.4f, -u * 17.6f); lineTo(-u * 2.6f, -u * 18.2f); close() }
                val hornR = Path().apply { moveTo(u * 2.2f, -u * 19.4f); quadraticTo(u * 5f, -u * 20.5f, u * 5.4f, -u * 17.6f); lineTo(u * 2.6f, -u * 18.2f); close() }
                drawPath(hornL, trim.copy(alpha = alpha)); drawPath(hornR, trim.copy(alpha = alpha))
                drawLine(trim.copy(alpha = alpha), Offset(-u * 1.6f, -u * 17.4f), Offset(u * 1.6f, -u * 17.4f), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
                if (family == EnemyFamily.GUARDIAN) {
                    val crown = Path().apply {
                        moveTo(-u * 2.2f, -u * 19.6f); lineTo(-u * 2.2f, -u * 22.2f); lineTo(-u * 1.1f, -u * 20.4f)
                        lineTo(0f, -u * 22.6f); lineTo(u * 1.1f, -u * 20.4f); lineTo(u * 2.2f, -u * 22.2f); lineTo(u * 2.2f, -u * 19.6f); close()
                    }
                    drawPath(crown, Color(0xFFFBBF24).copy(alpha = alpha))
                    drawCircle(Color(0xFFDC2626).copy(alpha = alpha), radius = u * 0.5f, center = Offset(0f, -u * 20.2f))
                }
                drawLine(armor, Offset(-u * 3.4f, -u * 13f), Offset(-u * 6f, -u * 15f), strokeWidth = u * 1.6f, cap = StrokeCap.Round)
                drawLine(trim.copy(alpha = 0.35f * alpha), Offset(-u * 6f, -u * 15f), Offset(-u * 11f, -u * 19f), strokeWidth = u * 2.0f, cap = StrokeCap.Round)
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 6f, -u * 15f), Offset(-u * 11f, -u * 19f), strokeWidth = u * 1.1f, cap = StrokeCap.Round)
            }
            EnemyFamily.FROST -> {
                val ice = Color(0xFF0E7490).copy(alpha = alpha)
                val iceLight = Color(0xFFA5F3FC).copy(alpha = alpha)
                drawRoundRect(Brush.verticalGradient(listOf(Color(0xFF155E75).copy(alpha = alpha), ice)), Offset(-u * 5f, -u * 13f), Size(u * 10f, u * 9f), CornerRadius(u * 2f, u * 2f))
                drawLine(iceLight.copy(alpha = 0.5f * alpha), Offset(-u * 3f, -u * 12f), Offset(-u * 1f, -u * 9f), strokeWidth = u * 0.5f)
                drawLine(iceLight.copy(alpha = 0.5f * alpha), Offset(u * 3.4f, -u * 11f), Offset(u * 1.8f, -u * 7.4f), strokeWidth = u * 0.5f)
                drawCircle(ice, radius = u * 3.2f, center = Offset(0f, -u * 15.5f))
                listOf(-3.4f to -18.6f, 0f to -19.8f, 3.4f to -18.6f).forEach { (sx, sy) ->
                    val spike = Path().apply {
                        moveTo(u * (sx - 1.1f), u * (sy + 2.4f)); lineTo(u * sx, u * sy); lineTo(u * (sx + 1.1f), u * (sy + 2.4f)); close()
                    }
                    drawPath(spike, iceLight)
                }
                // Shoulder shards
                listOf(-5.6f, 5.6f).forEach { sx ->
                    val shard = Path().apply {
                        moveTo(u * (sx - 1.2f), -u * 12.4f); lineTo(u * sx, -u * 15.4f); lineTo(u * (sx + 1.2f), -u * 12.4f); close()
                    }
                    drawPath(shard, iceLight)
                }
                drawCircle(iceLight, radius = u * 0.6f, center = Offset(-u * 1.3f, -u * 15.8f))
                drawCircle(iceLight, radius = u * 0.6f, center = Offset(u * 1.3f, -u * 15.8f))
                // Frost breath particles drifting toward hero
                if (!down) {
                    for (i in 0 until 5) {
                        val ph = (time * 0.35f + i * 0.2f) % 1f
                        drawCircle(iceLight.copy(alpha = 0.5f * alpha * (1f - ph)), radius = u * (0.5f + ph * 1.3f),
                            center = Offset(-u * 2.5f - ph * u * 7f, -u * 14.4f + sin(ph * 6f + i).toFloat() * u * 0.7f))
                    }
                }
                drawLine(ice, Offset(-u * 5f, -u * 11f), Offset(-u * 8f, -u * 5f), strokeWidth = u * 2.6f, cap = StrokeCap.Round)
                drawLine(ice, Offset(u * 5f, -u * 11f), Offset(u * 8f, -u * 5f), strokeWidth = u * 2.6f, cap = StrokeCap.Round)
                drawLine(ice, Offset(-u * 2.4f, -u * 4f), Offset(-u * 2.8f, 0f), strokeWidth = u * 2.2f, cap = StrokeCap.Round)
                drawLine(ice, Offset(u * 2.4f, -u * 4f), Offset(u * 2.8f, 0f), strokeWidth = u * 2.2f, cap = StrokeCap.Round)
                val corePulse = 0.85f + 0.15f * sin(time * 3f).toFloat()
                drawCircle(iceLight.copy(alpha = 0.3f * alpha), radius = u * 3f, center = Offset(0f, -u * 8.8f))
                val core = Path().apply {
                    moveTo(0f, -u * 11.4f); lineTo(u * 1.8f * corePulse, -u * 8.8f); lineTo(0f, -u * 6.2f); lineTo(-u * 1.8f * corePulse, -u * 8.8f); close()
                }
                drawPath(core, iceLight)
            }
            EnemyFamily.DRAKE -> {
                val body = Color(0xFF1E3A8A).copy(alpha = alpha)
                val wing = Color(0xFF3B82F6).copy(alpha = alpha)
                // Flapping wing (rotate around shoulder)
                val flap = sin(time * 4.4).toFloat() * 16f
                rotate(flap, Offset(u * 1f, -u * 10f)) {
                    val wingPath = Path().apply {
                        moveTo(u * 1f, -u * 12f); quadraticTo(u * 8f, -u * 21f, u * 12f, -u * 13.5f)
                        quadraticTo(u * 8f, -u * 14.5f, u * 6f, -u * 11.8f)
                        quadraticTo(u * 4f, -u * 13.2f, u * 3f, -u * 9.6f); close()
                    }
                    drawPath(wingPath, wing)
                    drawLine(Color(0xFF93C5FD).copy(alpha = alpha * 0.7f), Offset(u * 2f, -u * 11.4f), Offset(u * 10f, -u * 14.6f), strokeWidth = u * 0.5f)
                }
                drawRoundRect(Brush.verticalGradient(listOf(Color(0xFF2563EB).copy(alpha = alpha), body)), Offset(-u * 4f, -u * 10f), Size(u * 10f, u * 5.4f), CornerRadius(u * 2.4f, u * 2.4f))
                // Belly scales
                for (i in 0 until 3) {
                    drawArc(Color(0xFF93C5FD).copy(alpha = alpha * 0.6f), 10f, 160f, false, Offset(-u * 2f + i * u * 2.6f, -u * 6.6f), Size(u * 2.2f, u * 1.6f), style = Stroke(width = u * 0.4f))
                }
                val neck = Path().apply {
                    moveTo(-u * 3f, -u * 10f); lineTo(-u * 8f, -u * 13f); lineTo(-u * 9.6f, -u * 11f); lineTo(-u * 4.4f, -u * 7.6f); close()
                }
                drawPath(neck, body)
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 0.55f, center = Offset(-u * 7.4f, -u * 11.8f))
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 6.6f, -u * 13f), Offset(-u * 5.6f, -u * 15.4f), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 8.8f, -u * 11.2f), Offset(-u * 8.4f, -u * 10.2f), strokeWidth = u * 0.5f, cap = StrokeCap.Round)
                drawLine(body, Offset(u * 6f, -u * 8f), Offset(u * 10.5f, -u * 10.5f), strokeWidth = u * 1.8f, cap = StrokeCap.Round)
                val bolt = Path().apply {
                    moveTo(u * 10.5f, -u * 13f); lineTo(u * 9.6f, -u * 10.6f); lineTo(u * 10.8f, -u * 10.6f); lineTo(u * 9.8f, -u * 8.4f); lineTo(u * 11.8f, -u * 11.2f); lineTo(u * 10.8f, -u * 11.2f); close()
                }
                drawPath(bolt, Color(0xFFFDE68A).copy(alpha = alpha))
                // Lightning arcs flickering around body
                if (!down && sin(time * 9f) > 0.55f) {
                    drawLine(GoldText.copy(alpha = 0.8f * alpha), Offset(-u * 4f, -u * 12f), Offset(-u * 5.6f, -u * 9.6f), strokeWidth = u * 0.4f, cap = StrokeCap.Round)
                    drawLine(GoldText.copy(alpha = 0.8f * alpha), Offset(u * 3f, -u * 11.4f), Offset(u * 4.6f, -u * 9f), strokeWidth = u * 0.4f, cap = StrokeCap.Round)
                }
                listOf(-2.4f, 3.4f).forEach { lx ->
                    drawLine(body, Offset(u * lx, -u * 4.8f), Offset(u * lx, 0f), strokeWidth = u * 1.5f, cap = StrokeCap.Round)
                }
            }
            EnemyFamily.SENTINEL -> {
                val stone = Color(0xFF57534E).copy(alpha = alpha)
                drawRoundRect(Brush.verticalGradient(listOf(Color(0xFF78716C).copy(alpha = alpha), stone)), Offset(-u * 3.2f, -u * 14f), Size(u * 6.4f, u * 14f), CornerRadius(u * 1f, u * 1f))
                drawRoundRect(stone, Offset(-u * 4.4f, -u * 15.6f), Size(u * 8.8f, u * 2f), CornerRadius(u * 0.8f, u * 0.8f))
                drawRoundRect(stone, Offset(-u * 4f, -u * 1.8f), Size(u * 8f, u * 1.8f), CornerRadius(u * 0.6f, u * 0.6f))
                // Beacon core with rotating rune ring
                val corePulse = 0.85f + 0.15f * sin(time * 3.2).toFloat()
                drawCircle(EmberOrange.copy(alpha = 0.30f * alpha * corePulse), radius = u * 4.2f, center = Offset(0f, -u * 10f))
                drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 2f * corePulse, center = Offset(0f, -u * 10f))
                drawCircle(GoldText.copy(alpha = alpha), radius = u * 1f, center = Offset(0f, -u * 10f))
                for (i in 0 until 6) {
                    val ang = time * 0.9f + i * (PI / 3).toFloat()
                    val rx = cos(ang.toDouble()).toFloat() * u * 4.6f
                    val ry = -u * 10f + sin(ang.toDouble()).toFloat() * u * 4.6f
                    val rune = Path().apply {
                        moveTo(rx, ry - u * 0.9f); lineTo(rx + u * 0.65f, ry); lineTo(rx, ry + u * 0.9f); lineTo(rx - u * 0.65f, ry); close()
                    }
                    drawPath(rune, EmberOrange.copy(alpha = alpha * 0.9f))
                }
                // Beacon beam
                if (!down && !highContrast) {
                    val beamAlpha = 0.10f + 0.06f * sin(time * 2f).toFloat()
                    val beam = Path().apply {
                        moveTo(-u * 1.2f, -u * 15.6f); lineTo(u * 1.2f, -u * 15.6f); lineTo(u * 3.4f, -u * 26f); lineTo(-u * 3.4f, -u * 26f); close()
                    }
                    drawPath(beam, EmberOrange.copy(alpha = beamAlpha * alpha))
                }
                drawLine(Color.Black.copy(alpha = alpha * 0.6f), Offset(-u * 2f, -u * 6f), Offset(-u * 0.8f, -u * 3f), strokeWidth = u * 0.45f)
                drawLine(Color.Black.copy(alpha = alpha * 0.6f), Offset(u * 2.2f, -u * 13f), Offset(u * 1f, -u * 11f), strokeWidth = u * 0.45f)
            }
        }
        if (burning && !down) {
            // Rising flame particles
            for (i in 0 until 7) {
                val ph = (time * 0.7f + i * 0.14f) % 1f
                val fx = -u * 4f + hash(i * 5 + 2) * u * 8f
                val fy = -u * 3f - ph * u * 11f
                val r = u * (1.5f - ph * 0.9f)
                drawCircle(if (i % 2 == 0) EmberOrange.copy(alpha = 0.8f * (1f - ph)) else GoldText.copy(alpha = 0.75f * (1f - ph)), radius = r, center = Offset(fx + sin(time * 5f + i).toFloat() * u * 0.6f, fy))
            }
            listOf(-3f to -12f, 0f to -14f, 3f to -11f).forEach { (fx, fy) ->
                val flick = sin(time * 6f + fx).toFloat() * u * 0.4f
                val flame = Path().apply {
                    moveTo(u * fx, u * fy)
                    quadraticTo(u * (fx - 1.1f) + flick, u * (fy - 2.4f), u * fx + flick, u * (fy - 4.2f))
                    quadraticTo(u * (fx + 1.1f) + flick, u * (fy - 2.4f), u * fx, u * fy)
                    close()
                }
                drawPath(flame, EmberOrange.copy(alpha = 0.85f))
            }
        }
        if (flash > 0f) drawCircle(Color.White.copy(alpha = flash * 0.55f), radius = u * 12f, center = Offset(0f, -u * 9f))
        if (highContrast) drawCircle(Color.White, radius = u * 13f, center = Offset(0f, -u * 9f), style = Stroke(width = 1.5f))
        if (isBoss && !down) {
            drawLine(Color(0xFFFBBF24), Offset(-u * 6f, -u * 23f), Offset(u * 6f, -u * 23f), strokeWidth = u * 0.5f, cap = StrokeCap.Round)
        }
    }
}

// ---------------------------------------------------------------------------
// Combat effects
// ---------------------------------------------------------------------------

private fun DrawScope.drawSlash(heroX: Float, enemyX: Float, groundY: Float, unit: Float, p: Float, crit: Boolean, highContrast: Boolean) {
    val u = unit
    val cx = (heroX + enemyX) / 2f + u * 4f
    val cy = groundY - u * 11f
    val sweep = -120f + p * 190f
    val alpha = (1f - p * 0.6f).coerceIn(0f, 1f)
    // Sword trail arc
    drawArc(
        color = if (crit) GoldText.copy(alpha = alpha) else Color(0xFFE2E8F0).copy(alpha = alpha),
        startAngle = sweep - 70f, sweepAngle = 70f, useCenter = false,
        topLeft = Offset(cx - u * 9f, cy - u * 9f), size = Size(u * 18f, u * 18f),
        style = Stroke(width = u * (if (crit) 1.6f else 1.1f), cap = StrokeCap.Round)
    )
    drawArc(
        color = EmberOrange.copy(alpha = alpha * 0.55f),
        startAngle = sweep - 50f, sweepAngle = 50f, useCenter = false,
        topLeft = Offset(cx - u * 10.5f, cy - u * 10.5f), size = Size(u * 21f, u * 21f),
        style = Stroke(width = u * 0.7f, cap = StrokeCap.Round)
    )
    if (highContrast) {
        drawArc(Color.White.copy(alpha = alpha), sweep - 70f, 70f, false, Offset(cx - u * 11f, cy - u * 11f), Size(u * 22f, u * 22f), style = Stroke(width = 1.5f, cap = StrokeCap.Round))
    }
}

private fun DrawScope.drawSpeedLines(heroX: Float, groundY: Float, unit: Float, p: Float) {
    val u = unit
    val alpha = (1f - p).coerceIn(0f, 1f)
    for (i in 0 until 5) {
        val y = groundY - u * (6f + i * 2.2f)
        val len = u * (6f + hash(i * 7) * 6f) * (0.4f + p)
        drawLine(Color.White.copy(alpha = alpha * 0.6f), Offset(heroX - u * 6f - len, y), Offset(heroX - u * 6f, y), strokeWidth = u * 0.45f, cap = StrokeCap.Round)
    }
}

private fun DrawScope.drawFireball(heroX: Float, enemyX: Float, groundY: Float, unit: Float, p: Float, time: Float, highContrast: Boolean) {
    val u = unit
    val startX = heroX + u * 9f
    val startY = groundY - u * 17f
    val endX = enemyX - u * 3f
    val endY = groundY - u * 10f
    val travel = (p / 0.55f).coerceIn(0f, 1f)
    val ease = travel * travel * (3f - 2f * travel)
    val fx = startX + (endX - startX) * ease
    val fy = startY + (endY - startY) * ease - sin(ease * PI).toFloat() * u * 3f
    if (p < 0.55f) {
        // Trail particles
        for (i in 1..6) {
            val tp = (ease - i * 0.045f).coerceAtLeast(0f)
            val tx = startX + (endX - startX) * tp
            val ty = startY + (endY - startY) * tp - sin(tp * PI).toFloat() * u * 3f
            drawCircle(EmberOrange.copy(alpha = 0.55f * (1f - i / 7f)), radius = u * (2.2f - i * 0.25f), center = Offset(tx, ty + sin(time * 20f + i * 2f).toFloat() * u * 0.4f))
        }
        drawCircle(EmberOrange.copy(alpha = 0.35f), radius = u * 3.6f, center = Offset(fx, fy))
        drawCircle(EmberOrange, radius = u * 2.3f, center = Offset(fx, fy))
        drawCircle(GoldText, radius = u * 1.3f, center = Offset(fx, fy))
        drawCircle(Color.White, radius = u * 0.6f, center = Offset(fx, fy))
    } else {
        // Explosion burst
        val q = (p - 0.55f) / 0.45f
        drawCircle(EmberOrange.copy(alpha = 0.7f * (1f - q)), radius = u * (3f + q * 9f), center = Offset(endX, endY))
        drawCircle(GoldText.copy(alpha = 0.8f * (1f - q)), radius = u * (2f + q * 6f), center = Offset(endX, endY))
        for (i in 0 until 12) {
            val ang = hash(i * 3 + 1) * 2f * PI.toFloat()
            val dist = q * u * (8f + hash(i * 7 + 2) * 8f)
            drawCircle(if (i % 2 == 0) EmberOrange.copy(alpha = (1f - q)) else GoldText.copy(alpha = (1f - q)),
                radius = u * (0.9f - q * 0.5f).coerceAtLeast(0.2f),
                center = Offset(endX + cos(ang.toDouble()).toFloat() * dist, endY + sin(ang.toDouble()).toFloat() * dist))
        }
        if (highContrast) drawCircle(Color.White.copy(alpha = (1f - q)), radius = u * (3f + q * 9f), center = Offset(endX, endY), style = Stroke(2f))
    }
}

private fun DrawScope.drawImpactBurst(cx: Float, cy: Float, unit: Float, p: Float, crit: Boolean, color: Color) {
    val u = unit
    val q = p.coerceIn(0f, 1f)
    val alpha = (1f - q).coerceIn(0f, 1f)
    val rays = if (crit) 10 else 7
    val reach = u * (if (crit) 13f else 9f)
    for (i in 0 until rays) {
        val ang = (i.toFloat() / rays) * 2f * PI.toFloat() + 0.4f
        val inner = reach * 0.25f * q + u * 1f
        val outer = reach * q + u * 2f
        drawLine(
            if (crit) GoldText.copy(alpha = alpha) else color.copy(alpha = alpha),
            Offset(cx + cos(ang.toDouble()).toFloat() * inner, cy + sin(ang.toDouble()).toFloat() * inner),
            Offset(cx + cos(ang.toDouble()).toFloat() * outer, cy + sin(ang.toDouble()).toFloat() * outer),
            strokeWidth = u * (if (crit) 0.8f else 0.55f), cap = StrokeCap.Round
        )
    }
    drawCircle(Color.White.copy(alpha = alpha * 0.8f), radius = u * (2.5f + q * 2f), center = Offset(cx, cy))
}

private fun DrawScope.drawGuardBarrier(heroX: Float, groundY: Float, unit: Float, p: Float, time: Float) {
    val u = unit
    val alpha = sin((p.coerceIn(0f, 1f) * PI)).toFloat()
    val cx = heroX + u * 4f
    val cy = groundY - u * 10f
    drawArc(CyanGlow.copy(alpha = alpha * 0.85f), -75f, 150f, false, Offset(cx - u * 8f, cy - u * 10f), Size(u * 16f, u * 20f), style = Stroke(width = u * 0.9f, cap = StrokeCap.Round))
    drawArc(Color.White.copy(alpha = alpha * 0.5f), -60f, 120f, false, Offset(cx - u * 6.6f, cy - u * 8.6f), Size(u * 13.2f, u * 17.2f), style = Stroke(width = u * 0.5f, cap = StrokeCap.Round))
    for (i in 0 until 4) {
        val ang = -60f + i * 40f + sin(time * 6f + i).toFloat() * 4f
        val rad = ang * PI.toFloat() / 180f
        drawCircle(CyanGlow.copy(alpha = alpha), radius = u * 0.5f,
            center = Offset(cx + cos(rad.toDouble()).toFloat() * u * 8f, cy + sin(rad.toDouble()).toFloat() * u * 10f))
    }
}

private fun DrawScope.drawHealSparkles(heroX: Float, groundY: Float, unit: Float, p: Float, time: Float) {
    val u = unit
    for (i in 0 until 10) {
        val ph = (p * 1.2f + hash(i * 11) * 0.3f).coerceIn(0f, 1f)
        val x = heroX + (hash(i * 13 + 2) - 0.5f) * u * 12f + sin(time * 4f + i * 2f).toFloat() * u * 0.8f
        val y = groundY - ph * u * 18f
        val alpha = (1f - ph) * (if (p < 0.15f) p / 0.15f else 1f)
        val s = u * (0.8f + hash(i * 17) * 0.7f)
        drawLine(HpGreen.copy(alpha = alpha), Offset(x - s, y), Offset(x + s, y), strokeWidth = u * 0.45f, cap = StrokeCap.Round)
        drawLine(HpGreen.copy(alpha = alpha), Offset(x, y - s), Offset(x, y + s), strokeWidth = u * 0.45f, cap = StrokeCap.Round)
        drawCircle(Color.White.copy(alpha = alpha * 0.8f), radius = u * 0.35f, center = Offset(x, y))
    }
    drawCircle(HpGreen.copy(alpha = 0.18f * sin((p * PI)).toFloat()), radius = u * 10f, center = Offset(heroX, groundY - u * 9f))
}

private fun DrawScope.drawDissolveParticles(cx: Float, groundY: Float, unit: Float, dissolve: Float, time: Float, highContrast: Boolean) {
    val u = unit
    for (i in 0 until 16) {
        val ph = (dissolve * 1.3f + hash(i * 7 + 3) * 0.4f).coerceIn(0f, 1f)
        val x = cx + (hash(i * 11 + 5) - 0.5f) * u * 14f
        val y = groundY - hash(i * 13 + 7) * u * 16f - ph * u * 8f
        drawCircle(
            if (highContrast) Color.White.copy(alpha = 1f - ph) else EmberOrange.copy(alpha = 0.85f * (1f - ph)),
            radius = u * (0.9f - ph * 0.5f).coerceAtLeast(0.2f), center = Offset(x, y)
        )
    }
}

private fun DrawScope.drawVictoryConfetti(groundY: Float, progress: Float, time: Float, highContrast: Boolean) {
    val w = size.width
    val colors = listOf(EmberOrange, GoldText, HpGreen, CyanGlow, Color(0xFFF9A8D4))
    for (i in 0 until 36) {
        val ph = (progress * 0.9f + hash(i * 19 + 2) * 0.5f) % 1f
        val x = w * hash(i * 23 + 4) + sin(time * 2f + i * 1.9).toFloat() * 6f
        val y = ph * groundY
        val alpha = (1f - ph * 0.5f) * progress.coerceAtMost(1f)
        rotate(time * (60f + hash(i * 29) * 120f) + i * 40f, Offset(x, y)) {
            drawRect((if (highContrast) Color.White else colors[i % colors.size]).copy(alpha = alpha), Offset(x - 2.5f, y - 1.5f), Size(5f, 3f))
        }
    }
}

private fun DrawScope.drawDefeatVignette(progress: Float) {
    val w = size.width
    val h = size.height
    val a = 0.55f * progress.coerceIn(0f, 1f)
    drawRect(Brush.radialGradient(listOf(Color.Transparent, Color.Black.copy(alpha = a)), center = Offset(w / 2f, h / 2f), radius = w * 0.75f), size = size)
}

private fun DrawScope.drawBossBanner(
    measurer: androidx.compose.ui.text.TextMeasurer, name: String, progress: Float, highContrast: Boolean
) {
    val w = size.width
    val h = size.height
    // Sweep in (0..0.25), hold, sweep out (0.8..1)
    val sweep = when {
        progress < 0.25f -> progress / 0.25f
        progress > 0.8f -> 1f - (progress - 0.8f) / 0.2f
        else -> 1f
    }.coerceIn(0f, 1f)
    val eased = sweep * sweep * (3f - 2f * sweep)
    val bandH = h * 0.20f
    val bandY = h * 0.30f
    val bandW = w * 0.86f * eased
    val left = (w - bandW) / 2f
    drawRect(Color.Black.copy(alpha = 0.72f * eased), Offset(left, bandY), Size(bandW, bandH))
    drawLine(Color(0xFFFBBF24).copy(alpha = eased), Offset(left, bandY), Offset(left + bandW, bandY), strokeWidth = 2.5f)
    drawLine(Color(0xFFFBBF24).copy(alpha = eased), Offset(left, bandY + bandH), Offset(left + bandW, bandY + bandH), strokeWidth = 2.5f)
    if (eased > 0.6f) {
        val textAlpha = ((eased - 0.6f) / 0.4f).coerceIn(0f, 1f)
        val title = measurer.measure(name.uppercase(), TextStyle(color = Color(0xFFFBBF24).copy(alpha = textAlpha), fontSize = 20.sp, fontWeight = FontWeight.Black,
            shadow = Shadow(Color.Black.copy(alpha = textAlpha), Offset(2f, 2f), 4f)))
        drawText(title, topLeft = Offset((w - title.size.width) / 2f, bandY + bandH * 0.16f))
        val sub = measurer.measure("BOSS ENCOUNTER", TextStyle(color = (if (highContrast) Color.White else Color(0xFFFCA5A5)).copy(alpha = textAlpha), fontSize = 11.sp, fontWeight = FontWeight.Bold))
        drawText(sub, topLeft = Offset((w - sub.size.width) / 2f, bandY + bandH * 0.58f))
    }
}

// ---------------------------------------------------------------------------
// Area banner (World Map cards) — animated
// ---------------------------------------------------------------------------

@Composable
fun AreaBanner(area: Area, highContrast: Boolean, modifier: Modifier = Modifier) {
    val palette = paletteFor(area.id, highContrast)
    val transition = rememberInfiniteTransition(label = "bannerClock")
    val time by transition.animateFloat(
        initialValue = 0f, targetValue = 3600f,
        animationSpec = infiniteRepeatable(tween(3_600_000, easing = LinearEasing), RepeatMode.Restart),
        label = "bannerTime"
    )
    Canvas(modifier = modifier.fillMaxWidth().height(72.dp).clip(RoundedCornerShape(10.dp))) {
        val w = size.width
        val h = size.height
        val groundY = h * 0.8f
        drawBackdrop(area.id, palette, groundY, time, highContrast)
        drawAmbientParticles(area.id, palette, groundY, time, highContrast)
        // Traveling shimmer band
        if (!highContrast) {
            val shimmerX = ((time * 0.07f) % 1.4f - 0.2f) * w
            drawRect(
                Brush.horizontalGradient(listOf(Color.Transparent, Color.White.copy(alpha = 0.10f), Color.Transparent)),
                Offset(shimmerX, 0f), Size(w * 0.22f, h)
            )
        }
    }
}

// ---------------------------------------------------------------------------
// Drawn icons (replace emoji so every device renders the same)
// ---------------------------------------------------------------------------

enum class GameIconKind { SWORD, SHIELD, BOLT, FLAME, WIND, POTION, COIN, GEM, MAP, PIN, MONSTER, SNOW, STAR }

@Composable
fun GameIcon(kind: GameIconKind, modifier: Modifier = Modifier, tint: Color = Color.White) {
    Canvas(modifier = modifier.size(20.dp)) {
        val u = size.minDimension / 20f
        val c = Offset(size.width / 2f, size.height / 2f)
        when (kind) {
            GameIconKind.SWORD -> {
                drawLine(Color(0xFFE2E8F0), Offset(c.x - 6f * u, c.y + 6f * u), Offset(c.x + 6.5f * u, c.y - 6.5f * u), strokeWidth = 2.2f * u, cap = StrokeCap.Round)
                drawLine(EmberOrange, Offset(c.x - 6f * u, c.y + 6f * u), Offset(c.x + 6.5f * u, c.y - 6.5f * u), strokeWidth = 0.8f * u, cap = StrokeCap.Round)
                drawLine(EmberDeep, Offset(c.x - 4.4f * u, c.y + 2.4f * u), Offset(c.x - 2.4f * u, c.y + 4.4f * u), strokeWidth = 1.8f * u, cap = StrokeCap.Round)
                drawCircle(EmberDeep, radius = 1.4f * u, center = Offset(c.x - 6.6f * u, c.y + 6.6f * u))
            }
            GameIconKind.SHIELD -> {
                val p = Path().apply {
                    moveTo(c.x, c.y - 8f * u)
                    lineTo(c.x + 6f * u, c.y - 5.6f * u)
                    lineTo(c.x + 6f * u, c.y + 1f * u)
                    quadraticTo(c.x + 6f * u, c.y + 6f * u, c.x, c.y + 8.4f * u)
                    quadraticTo(c.x - 6f * u, c.y + 6f * u, c.x - 6f * u, c.y + 1f * u)
                    lineTo(c.x - 6f * u, c.y - 5.6f * u)
                    close()
                }
                drawPath(p, Steel)
                drawCircle(EmberOrange, radius = 2f * u, center = c)
            }
            GameIconKind.BOLT -> {
                val p = Path().apply {
                    moveTo(c.x + 2.2f * u, c.y - 8.4f * u); lineTo(c.x - 3.4f * u, c.y + 1.2f * u); lineTo(c.x - 0.2f * u, c.y + 1.2f * u)
                    lineTo(c.x - 2.2f * u, c.y + 8.4f * u); lineTo(c.x + 3.6f * u, c.y - 1.4f * u); lineTo(c.x + 0.4f * u, c.y - 1.4f * u); close()
                }
                drawPath(p, Color(0xFFFDE68A))
            }
            GameIconKind.FLAME -> {
                val p = Path().apply {
                    moveTo(c.x, c.y + 8f * u)
                    cubicTo(c.x - 5.4f * u, c.y + 4.4f * u, c.x - 4.6f * u, c.y - 1f * u, c.x - 1.6f * u, c.y - 4.4f * u)
                    cubicTo(c.x - 0.8f * u, c.y - 6.4f * u, c.x + 0.4f * u, c.y - 8.2f * u, c.x + 1.6f * u, c.y - 8.6f * u)
                    cubicTo(c.x + 1.8f * u, c.y - 5.4f * u, c.x + 5f * u, c.y - 3f * u, c.x + 4.8f * u, c.y + 1.4f * u)
                    cubicTo(c.x + 4.6f * u, c.y + 5.4f * u, c.x + 2.6f * u, c.y + 8f * u, c.x, c.y + 8f * u)
                    close()
                }
                drawPath(p, EmberOrange)
                drawCircle(Color(0xFFFDE68A), radius = 1.9f * u, center = Offset(c.x + 0.4f * u, c.y + 3.6f * u))
            }
            GameIconKind.WIND -> {
                drawLine(Color(0xFFA5F3FC), Offset(c.x - 7f * u, c.y - 3.4f * u), Offset(c.x + 3f * u, c.y - 3.4f * u), strokeWidth = 1.8f * u, cap = StrokeCap.Round)
                drawArc(Color(0xFFA5F3FC), -90f, 200f, false, Offset(c.x + 1f * u, c.y - 6.4f * u), Size(6f * u, 6f * u), style = Stroke(width = 1.8f * u, cap = StrokeCap.Round))
                drawLine(Color(0xFFA5F3FC), Offset(c.x - 7f * u, c.y + 1.4f * u), Offset(c.x + 5f * u, c.y + 1.4f * u), strokeWidth = 1.8f * u, cap = StrokeCap.Round)
                drawLine(Color(0xFFA5F3FC), Offset(c.x - 7f * u, c.y + 5.6f * u), Offset(c.x + 1f * u, c.y + 5.6f * u), strokeWidth = 1.8f * u, cap = StrokeCap.Round)
            }
            GameIconKind.POTION -> {
                drawCircle(Color(0xFFF472B6), radius = 5.2f * u, center = Offset(c.x, c.y + 2.6f * u))
                drawRect(Color(0xFFF472B6), Offset(c.x - 1.5f * u, c.y - 5.4f * u), Size(3f * u, 4.4f * u))
                drawRect(Color(0xFF92400E), Offset(c.x - 1.9f * u, c.y - 7.6f * u), Size(3.8f * u, 2.4f * u))
                drawCircle(Color.White.copy(alpha = 0.5f), radius = 1.5f * u, center = Offset(c.x - 1.8f * u, c.y + 0.8f * u))
            }
            GameIconKind.COIN -> {
                drawCircle(Color(0xFFFBBF24), radius = 7.4f * u, center = c)
                drawCircle(Color(0xFFF59E0B), radius = 7.4f * u, center = c, style = Stroke(width = 1.4f * u))
                drawCircle(Color(0xFFB45309), radius = 3.4f * u, center = c, style = Stroke(width = 1.2f * u))
            }
            GameIconKind.GEM -> {
                val p = Path().apply {
                    moveTo(c.x - 6.4f * u, c.y - 3.4f * u); lineTo(c.x - 2.4f * u, c.y - 7f * u); lineTo(c.x + 2.4f * u, c.y - 7f * u)
                    lineTo(c.x + 6.4f * u, c.y - 3.4f * u); lineTo(c.x, c.y + 7.6f * u); close()
                }
                drawPath(p, Color(0xFF67E8F9))
                drawLine(Color.White.copy(alpha = 0.7f), Offset(c.x - 6.4f * u, c.y - 3.4f * u), Offset(c.x + 6.4f * u, c.y - 3.4f * u), strokeWidth = 1f * u)
                drawLine(Color.White.copy(alpha = 0.7f), Offset(c.x - 2.4f * u, c.y - 3.4f * u), Offset(c.x, c.y + 7.6f * u), strokeWidth = 1f * u)
                drawLine(Color.White.copy(alpha = 0.7f), Offset(c.x + 2.4f * u, c.y - 3.4f * u), Offset(c.x, c.y + 7.6f * u), strokeWidth = 1f * u)
            }
            GameIconKind.MAP -> {
                val p = Path().apply {
                    moveTo(c.x - 7.4f * u, c.y - 5.4f * u); lineTo(c.x - 2.4f * u, c.y - 7.4f * u); lineTo(c.x + 2.4f * u, c.y - 5.4f * u); lineTo(c.x + 7.4f * u, c.y - 7.4f * u)
                    lineTo(c.x + 7.4f * u, c.y + 5.4f * u); lineTo(c.x + 2.4f * u, c.y + 7.4f * u); lineTo(c.x - 2.4f * u, c.y + 5.4f * u); lineTo(c.x - 7.4f * u, c.y + 7.4f * u); close()
                }
                drawPath(p, Color(0xFFFDE68A))
                drawLine(EmberDeep, Offset(c.x - 2.4f * u, c.y - 7.4f * u), Offset(c.x - 2.4f * u, c.y + 5.4f * u), strokeWidth = 1f * u)
                drawLine(EmberDeep, Offset(c.x + 2.4f * u, c.y - 5.4f * u), Offset(c.x + 2.4f * u, c.y + 7.4f * u), strokeWidth = 1f * u)
                drawCircle(Color(0xFFDC2626), radius = 1.6f * u, center = Offset(c.x + 3.6f * u, c.y - 0.4f * u))
            }
            GameIconKind.PIN -> {
                val p = Path().apply {
                    moveTo(c.x, c.y + 8.4f * u)
                    cubicTo(c.x - 5.6f * u, c.y + 2f * u, c.x - 5.6f * u, c.y - 2f * u, c.x - 5.6f * u, c.y - 2.6f * u)
                    cubicTo(c.x - 5.6f * u, c.y - 6.6f * u, c.x - 3f * u, c.y - 8.4f * u, c.x, c.y - 8.4f * u)
                    cubicTo(c.x + 3f * u, c.y - 8.4f * u, c.x + 5.6f * u, c.y - 6.6f * u, c.x + 5.6f * u, c.y - 2.6f * u)
                    cubicTo(c.x + 5.6f * u, c.y - 2f * u, c.x + 5.6f * u, c.y + 2f * u, c.x, c.y + 8.4f * u)
                    close()
                }
                drawPath(p, Color(0xFFDC2626))
                drawCircle(Color.White, radius = 2.2f * u, center = Offset(c.x, c.y - 2.8f * u))
            }
            GameIconKind.MONSTER -> {
                val hornL = Path().apply { moveTo(c.x - 4.4f * u, c.y - 4.6f * u); lineTo(c.x - 7.4f * u, c.y - 8f * u); lineTo(c.x - 2.6f * u, c.y - 6.6f * u); close() }
                val hornR = Path().apply { moveTo(c.x + 4.4f * u, c.y - 4.6f * u); lineTo(c.x + 7.4f * u, c.y - 8f * u); lineTo(c.x + 2.6f * u, c.y - 6.6f * u); close() }
                drawPath(hornL, Color(0xFFA78BFA)); drawPath(hornR, Color(0xFFA78BFA))
                drawCircle(Color(0xFF7C3AED), radius = 6.4f * u, center = Offset(c.x, c.y + 0.6f * u))
                drawCircle(Color.White, radius = 1.5f * u, center = Offset(c.x - 2.4f * u, c.y - 0.8f * u))
                drawCircle(Color.White, radius = 1.5f * u, center = Offset(c.x + 2.4f * u, c.y - 0.8f * u))
                drawCircle(Color(0xFF1E1B4B), radius = 0.7f * u, center = Offset(c.x - 2.4f * u, c.y - 0.8f * u))
                drawCircle(Color(0xFF1E1B4B), radius = 0.7f * u, center = Offset(c.x + 2.4f * u, c.y - 0.8f * u))
                val fangL = Path().apply { moveTo(c.x - 2.6f * u, c.y + 3.4f * u); lineTo(c.x - 1.6f * u, c.y + 5.8f * u); lineTo(c.x - 0.6f * u, c.y + 3.4f * u); close() }
                val fangR = Path().apply { moveTo(c.x + 0.6f * u, c.y + 3.4f * u); lineTo(c.x + 1.6f * u, c.y + 5.8f * u); lineTo(c.x + 2.6f * u, c.y + 3.4f * u); close() }
                drawPath(fangL, Color.White); drawPath(fangR, Color.White)
            }
            GameIconKind.SNOW -> {
                val col = Color(0xFFA5F3FC)
                drawLine(col, Offset(c.x, c.y - 7.6f * u), Offset(c.x, c.y + 7.6f * u), strokeWidth = 1.7f * u, cap = StrokeCap.Round)
                drawLine(col, Offset(c.x - 6.6f * u, c.y - 3.8f * u), Offset(c.x + 6.6f * u, c.y + 3.8f * u), strokeWidth = 1.7f * u, cap = StrokeCap.Round)
                drawLine(col, Offset(c.x + 6.6f * u, c.y - 3.8f * u), Offset(c.x - 6.6f * u, c.y + 3.8f * u), strokeWidth = 1.7f * u, cap = StrokeCap.Round)
                drawCircle(col, radius = 1.6f * u, center = c)
            }
            GameIconKind.STAR -> {
                val p = Path()
                for (i in 0 until 10) {
                    val r = if (i % 2 == 0) 8f * u else 3.4f * u
                    val a = -PI / 2 + i * PI / 5
                    val px = c.x + (r * cos(a)).toFloat()
                    val py = c.y + (r * sin(a)).toFloat()
                    if (i == 0) p.moveTo(px, py) else p.lineTo(px, py)
                }
                p.close()
                drawPath(p, Color(0xFFFDE68A))
            }
        }
    }
}
