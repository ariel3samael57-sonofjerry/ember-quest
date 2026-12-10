package com.emberquest.game

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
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
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.sin

// ---------------------------------------------------------------------------
// Ember Quest drawn art layer (rc5).
// Every visual here is drawn in code with Compose Canvas: no image assets and
// no emoji, so the game renders identically on any device/font. Text, game
// logic, saves, and accessibility settings are untouched; highContrast swaps
// gradients for flat black backgrounds with white outlines and saturated fills.
// ---------------------------------------------------------------------------

private val EmberOrange = Color(0xFFF59E0B)
private val EmberDeep = Color(0xFFB45309)
private val Steel = Color(0xFF94A3B8)
private val SteelDark = Color(0xFF475569)
private val HeroCape = Color(0xFF7C2D12)
private val HpGreen = Color(0xFF34D399)
private val HpRed = Color(0xFFF87171)
private val HpTrack = Color(0xFF111827)

private data class AreaPalette(
    val skyTop: Color, val skyBottom: Color, val ground: Color, val silhouette: Color, val accent: Color
)

private fun paletteFor(areaId: String, highContrast: Boolean): AreaPalette {
    if (highContrast) return AreaPalette(Color.Black, Color.Black, Color(0xFF1F2937), Color.White, Color.Yellow)
    return when (areaId) {
        "caves" -> AreaPalette(Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF1F2937), Color(0xFF111827), Color(0xFF67E8F9))
        "ridge" -> AreaPalette(Color(0xFF431407), Color(0xFF9A3412), Color(0xFF292524), Color(0xFF1C1917), Color(0xFFFBBF24))
        "citadel" -> AreaPalette(Color(0xFF0F172A), Color(0xFF334155), Color(0xFF1E293B), Color(0xFF020617), Color(0xFFA78BFA))
        else -> AreaPalette(Color(0xFF052E16), Color(0xFF166534), Color(0xFF14532D), Color(0xFF052E16), Color(0xFF86EFAC))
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

// ---------------------------------------------------------------------------
// Battle scene
// ---------------------------------------------------------------------------

@Composable
fun BattleScene(state: GameState, modifier: Modifier = Modifier) {
    val area = WorldMap.areas.firstOrNull { it.id == state.currentArea } ?: WorldMap.areas.first()
    val palette = paletteFor(area.id, state.highContrast)
    val family = familyFor(state.enemy)

    val transition = rememberInfiniteTransition(label = "battleIdle")
    val bobPhase by transition.animateFloat(
        initialValue = 0f, targetValue = (2 * PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(1600, easing = FastOutSlowInEasing), RepeatMode.Restart),
        label = "bob"
    )

    // Hit feedback driven by HP changes in existing battle state.
    val enemyFlash = remember { Animatable(0f) }
    val heroFlash = remember { Animatable(0f) }
    var prevEnemyHp by remember { mutableStateOf(state.enemy.hp) }
    var prevHeroHp by remember { mutableStateOf(state.hero.hp) }
    LaunchedEffect(state.enemy.hp) {
        if (state.enemy.hp < prevEnemyHp) {
            enemyFlash.snapTo(0f); enemyFlash.animateTo(1f, tween(90)); enemyFlash.animateTo(0f, tween(260))
        }
        prevEnemyHp = state.enemy.hp
    }
    LaunchedEffect(state.hero.hp) {
        if (state.hero.hp < prevHeroHp) {
            heroFlash.snapTo(0f); heroFlash.animateTo(1f, tween(90)); heroFlash.animateTo(0f, tween(260))
        }
        prevHeroHp = state.hero.hp
    }

    Canvas(
        modifier = modifier.fillMaxWidth().height(220.dp).clip(RoundedCornerShape(12.dp))
    ) {
        val w = size.width
        val h = size.height
        val groundY = h * 0.78f

        // Sky + ground
        if (state.highContrast) {
            drawRect(Color.Black, size = size)
        } else {
            drawRect(Brush.verticalGradient(listOf(palette.skyTop, palette.skyBottom)), size = Size(w, groundY))
        }
        drawRect(palette.ground, topLeft = Offset(0f, groundY), size = Size(w, h - groundY))
        drawLine(palette.accent, Offset(0f, groundY), Offset(w, groundY), strokeWidth = 2f)

        drawAreaBackdrop(area.id, palette, groundY, state.highContrast)

        val bob = sin(bobPhase.toDouble()).toFloat() * h * 0.012f
        val enemyBob = sin(bobPhase.toDouble() + PI).toFloat() * h * 0.012f

        // Hero lunges toward the enemy when the enemy takes a hit, and vice versa.
        val heroLunge = enemyFlash.value * w * 0.06f
        val enemyLunge = heroFlash.value * w * 0.06f

        val heroX = w * 0.26f + heroLunge
        val enemyScale = when {
            state.enemy.isBoss -> 1.45f
            state.enemy.name.contains("Elite") -> 1.25f
            else -> 1.0f
        }
        val enemyX = w * 0.74f - enemyLunge

        val enemyDown = state.battleOver && state.victory
        val heroDown = state.battleOver && !state.victory

        drawHero(
            cx = heroX, groundY = groundY + bob * 0.3f, unit = h * 0.011f,
            flash = heroFlash.value, down = heroDown, defending = state.defending && !state.battleOver,
            highContrast = state.highContrast
        )
        drawEnemy(
            family = family, cx = enemyX, groundY = groundY + enemyBob * 0.3f,
            unit = h * 0.011f * enemyScale, flash = enemyFlash.value, down = enemyDown,
            burning = state.enemyBurnTurns > 0, isBoss = state.enemy.isBoss,
            highContrast = state.highContrast
        )

        // HP bars over both figures (the text meters below the scene remain).
        drawHpBar(heroX, groundY - h * 0.52f, w * 0.20f, state.hero.hp, state.hero.maxHp, HpGreen)
        drawHpBar(enemyX, groundY - h * 0.52f * enemyScale, w * 0.20f, state.enemy.hp, state.enemy.maxHp, HpRed)

        if (state.battleOver) {
            drawRect(Color.Black.copy(alpha = 0.25f), size = size)
        }
    }
}

private fun DrawScope.drawHpBar(cx: Float, top: Float, width: Float, hp: Int, maxHp: Int, color: Color) {
    val barH = 7f
    val frac = if (maxHp <= 0) 0f else (hp.toFloat() / maxHp).coerceIn(0f, 1f)
    val left = cx - width / 2f
    drawRoundRect(HpTrack, Offset(left - 1.5f, top - 1.5f), Size(width + 3f, barH + 3f), CornerRadius(4f, 4f))
    drawRoundRect(color, Offset(left, top), Size(width * frac, barH), CornerRadius(3f, 3f))
}

private fun DrawScope.drawAreaBackdrop(areaId: String, p: AreaPalette, groundY: Float, highContrast: Boolean) {
    val w = size.width
    val stroke = if (highContrast) Stroke(width = 2.5f) else null
    fun fillOrStroke(path: Path, color: Color) {
        if (stroke != null) drawPath(path, Color.White, style = stroke) else drawPath(path, color)
    }
    when (areaId) {
        "caves" -> {
            // Crystal clusters
            listOf(0.08f, 0.45f, 0.92f).forEachIndexed { i, fx ->
                val bx = w * fx
                val tall = groundY * (0.30f + i * 0.06f)
                val path = Path().apply {
                    moveTo(bx - 14f, groundY); lineTo(bx, groundY - tall); lineTo(bx + 14f, groundY); close()
                    moveTo(bx + 8f, groundY); lineTo(bx + 20f, groundY - tall * 0.6f); lineTo(bx + 30f, groundY); close()
                }
                fillOrStroke(path, p.accent.copy(alpha = 0.8f))
            }
        }
        "ridge" -> {
            // Volcano + ember sparks
            val path = Path().apply {
                moveTo(w * 0.36f, groundY); lineTo(w * 0.50f, groundY * 0.35f); lineTo(w * 0.64f, groundY); close()
            }
            fillOrStroke(path, p.silhouette)
            drawCircle(p.accent, radius = 5f, center = Offset(w * 0.50f, groundY * 0.38f))
            listOf(0.2f to 0.3f, 0.7f to 0.2f, 0.85f to 0.45f, 0.12f to 0.55f).forEach { (fx, fy) ->
                drawCircle(EmberOrange, radius = 2.5f, center = Offset(w * fx, groundY * fy))
            }
        }
        "citadel" -> {
            // Fortress towers
            listOf(0.06f to 0.55f, 0.86f to 0.65f).forEach { (fx, fh) ->
                val tw = w * 0.10f
                val th = groundY * fh
                val left = w * fx
                if (highContrast) {
                    drawRect(Color.White, Offset(left, groundY - th), Size(tw, th), style = Stroke(2.5f))
                } else {
                    drawRect(p.silhouette, Offset(left, groundY - th), Size(tw, th))
                }
                drawRect(p.accent, Offset(left + tw * 0.35f, groundY - th * 0.75f), Size(tw * 0.3f, th * 0.14f))
                drawLine(p.accent, Offset(left + tw / 2f, groundY - th), Offset(left + tw / 2f, groundY - th - 12f), strokeWidth = 2f)
            }
        }
        else -> {
            // Glade trees
            listOf(0.07f, 0.5f, 0.93f).forEachIndexed { i, fx ->
                val bx = w * fx
                val th = groundY * (0.42f + i * 0.05f)
                val path = Path().apply {
                    moveTo(bx - 18f, groundY); lineTo(bx, groundY - th); lineTo(bx + 18f, groundY); close()
                    moveTo(bx - 12f, groundY - th * 0.45f); lineTo(bx, groundY - th * 1.05f); lineTo(bx + 12f, groundY - th * 0.45f); close()
                }
                fillOrStroke(path, p.silhouette)
            }
        }
    }
}

private fun DrawScope.drawHero(cx: Float, groundY: Float, unit: Float, flash: Float, down: Boolean, defending: Boolean, highContrast: Boolean) {
    val u = unit
    val sink = if (down) u * 6f else 0f
    val alpha = if (down) 0.55f else 1f
    translate(left = cx, top = groundY + sink) {
        // Cape
        val cape = Path().apply {
            moveTo(-u * 3f, -u * 14f); lineTo(-u * 7f, -u * 2f); lineTo(-u * 2f, -u * 2f); close()
        }
        drawPath(cape, HeroCape.copy(alpha = alpha))
        // Legs
        drawLine(SteelDark.copy(alpha = alpha), Offset(-u * 1.5f, -u * 6f), Offset(-u * 2f, 0f), strokeWidth = u * 1.6f, cap = StrokeCap.Round)
        drawLine(SteelDark.copy(alpha = alpha), Offset(u * 1.5f, -u * 6f), Offset(u * 2.5f, 0f), strokeWidth = u * 1.6f, cap = StrokeCap.Round)
        // Body armor
        drawRoundRect(Steel.copy(alpha = alpha), Offset(-u * 3.4f, -u * 14f), Size(u * 6.8f, u * 8.5f), CornerRadius(u * 1.6f, u * 1.6f))
        drawRoundRect(SteelDark.copy(alpha = alpha), Offset(-u * 3.4f, -u * 8f), Size(u * 6.8f, u * 1.2f), CornerRadius(u * 0.6f, u * 0.6f))
        // Ember emblem
        drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 1.3f, center = Offset(0f, -u * 11f))
        // Helmet + plume
        drawCircle(Steel.copy(alpha = alpha), radius = u * 2.6f, center = Offset(0f, -u * 16.5f))
        drawRect(SteelDark.copy(alpha = alpha), Offset(-u * 2.6f, -u * 16.8f), Size(u * 5.2f, u * 1.1f))
        val plume = Path().apply {
            moveTo(-u * 0.5f, -u * 19f); quadraticTo(-u * 3.5f, -u * 21f, -u * 4.5f, -u * 18f); lineTo(-u * 1f, -u * 18.2f); close()
        }
        drawPath(plume, EmberOrange.copy(alpha = alpha))
        // Visor slit
        drawLine(Color.Black.copy(alpha = alpha), Offset(u * 0.4f, -u * 16.2f), Offset(u * 2.2f, -u * 16.2f), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
        // Shield arm (front)
        drawRoundRect(SteelDark.copy(alpha = alpha), Offset(u * 2.6f, -u * 13.5f), Size(u * 3.4f, u * 6.5f), CornerRadius(u * 1.2f, u * 1.2f))
        drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 0.9f, center = Offset(u * 4.3f, -u * 10.2f))
        if (defending) {
            drawRoundRect(Color(0xFF67E8F9).copy(alpha = 0.5f), Offset(u * 2.2f, -u * 14.5f), Size(u * 4.4f, u * 8.5f), CornerRadius(u * 1.6f, u * 1.6f), style = Stroke(width = u * 0.5f))
        }
        // Sword arm raised
        drawLine(Steel.copy(alpha = alpha), Offset(u * 3f, -u * 13f), Offset(u * 6f, -u * 16f), strokeWidth = u * 1.5f, cap = StrokeCap.Round)
        drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(u * 6f, -u * 16f), Offset(u * 10.5f, -u * 20.5f), strokeWidth = u * 0.9f, cap = StrokeCap.Round)
        drawLine(EmberOrange.copy(alpha = alpha), Offset(u * 6f, -u * 16f), Offset(u * 10.5f, -u * 20.5f), strokeWidth = u * 0.35f, cap = StrokeCap.Round)
        drawLine(EmberDeep.copy(alpha = alpha), Offset(u * 5.2f, -u * 15f), Offset(u * 6.8f, -u * 17f), strokeWidth = u * 0.8f, cap = StrokeCap.Round)
        if (flash > 0f) drawCircle(Color.White.copy(alpha = flash * 0.55f), radius = u * 11f, center = Offset(0f, -u * 10f))
        if (highContrast) drawCircle(Color.White, radius = u * 12f, center = Offset(0f, -u * 10f), style = Stroke(width = 1.5f))
    }
}

private fun DrawScope.drawEnemy(
    family: EnemyFamily, cx: Float, groundY: Float, unit: Float, flash: Float,
    down: Boolean, burning: Boolean, isBoss: Boolean, highContrast: Boolean
) {
    val u = unit
    val sink = if (down) u * 5f else 0f
    val alpha = if (down) 0.5f else 1f
    translate(left = cx, top = groundY + sink) {
        when (family) {
            EnemyFamily.SLIME -> {
                val body = Path().apply {
                    moveTo(-u * 6f, 0f)
                    cubicTo(-u * 6f, -u * 8f, -u * 3f, -u * 11f, 0f, -u * 11f)
                    cubicTo(u * 3f, -u * 11f, u * 6f, -u * 8f, u * 6f, 0f)
                    close()
                }
                drawPath(body, Color(0xFF4ADE80).copy(alpha = 0.85f * alpha))
                drawCircle(Color.White.copy(alpha = 0.35f * alpha), radius = u * 1.6f, center = Offset(-u * 2.4f, -u * 7.5f))
                drawCircle(Color(0xFF14532D).copy(alpha = alpha), radius = u * 0.8f, center = Offset(-u * 2f, -u * 5f))
                drawCircle(Color(0xFF14532D).copy(alpha = alpha), radius = u * 0.8f, center = Offset(u * 1.6f, -u * 5f))
                drawArc(Color(0xFF14532D).copy(alpha = alpha), 20f, 140f, false, Offset(-u * 1.6f, -u * 4.4f), Size(u * 3.2f, u * 2.4f), style = Stroke(width = u * 0.5f, cap = StrokeCap.Round))
            }
            EnemyFamily.GOBLIN -> {
                // Ears
                val earL = Path().apply { moveTo(-u * 2f, -u * 13f); lineTo(-u * 7f, -u * 15f); lineTo(-u * 2.4f, -u * 11f); close() }
                val earR = Path().apply { moveTo(u * 2f, -u * 13f); lineTo(u * 7f, -u * 15f); lineTo(u * 2.4f, -u * 11f); close() }
                drawPath(earL, Color(0xFF65A30D).copy(alpha = alpha)); drawPath(earR, Color(0xFF65A30D).copy(alpha = alpha))
                drawRoundRect(Color(0xFF3F6212).copy(alpha = alpha), Offset(-u * 3f, -u * 10f), Size(u * 6f, u * 6f), CornerRadius(u * 1.4f, u * 1.4f))
                drawCircle(Color(0xFF84CC16).copy(alpha = alpha), radius = u * 2.8f, center = Offset(0f, -u * 12.5f))
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 0.55f, center = Offset(-u * 1.2f, -u * 12.8f))
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 0.55f, center = Offset(u * 1.2f, -u * 12.8f))
                drawLine(Color(0xFF365314).copy(alpha = alpha), Offset(-u * 1.5f, -u * 4f), Offset(-u * 2f, 0f), strokeWidth = u * 1.4f, cap = StrokeCap.Round)
                drawLine(Color(0xFF365314).copy(alpha = alpha), Offset(u * 1.5f, -u * 4f), Offset(u * 2f, 0f), strokeWidth = u * 1.4f, cap = StrokeCap.Round)
                // Dagger toward hero (left)
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 3f, -u * 8f), Offset(-u * 7f, -u * 10f), strokeWidth = u * 0.8f, cap = StrokeCap.Round)
            }
            EnemyFamily.WOLF -> {
                val fur = Color(0xFF44403C).copy(alpha = alpha)
                // Body
                drawRoundRect(fur, Offset(-u * 6f, -u * 8.5f), Size(u * 11f, u * 4.6f), CornerRadius(u * 2.2f, u * 2.2f))
                // Head (left, toward hero)
                val head = Path().apply {
                    moveTo(-u * 5f, -u * 9f); lineTo(-u * 9.5f, -u * 7f); lineTo(-u * 9f, -u * 5.4f); lineTo(-u * 5f, -u * 5.6f); close()
                }
                drawPath(head, fur)
                val ear = Path().apply { moveTo(-u * 6f, -u * 9f); lineTo(-u * 5.4f, -u * 11.4f); lineTo(-u * 4.2f, -u * 9.2f); close() }
                drawPath(ear, fur)
                drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 0.55f, center = Offset(-u * 6.8f, -u * 7.6f))
                // Ember mane + tail flame
                val mane = Path().apply {
                    moveTo(-u * 4.6f, -u * 10.5f); lineTo(-u * 2.6f, -u * 8.4f); lineTo(-u * 4.8f, -u * 6.4f); close()
                }
                drawPath(mane, EmberOrange.copy(alpha = alpha))
                val tail = Path().apply {
                    moveTo(u * 5f, -u * 8f); quadraticTo(u * 8.5f, -u * 10f, u * 8f, -u * 6.4f); quadraticTo(u * 6.6f, -u * 7.4f, u * 5f, -u * 6.8f); close()
                }
                drawPath(tail, EmberOrange.copy(alpha = alpha))
                // Legs
                listOf(-4.4f, -2.6f, 2.8f, 4.4f).forEach { lx ->
                    drawLine(fur, Offset(u * lx, -u * 4.2f), Offset(u * lx, 0f), strokeWidth = u * 1.2f, cap = StrokeCap.Round)
                }
            }
            EnemyFamily.WARDEN, EnemyFamily.GUARDIAN -> {
                val armor = Color(0xFF1E293B).copy(alpha = alpha)
                val trim = if (family == EnemyFamily.GUARDIAN) Color(0xFFFBBF24) else Color(0xFFA78BFA)
                drawLine(armor, Offset(-u * 1.6f, -u * 6.5f), Offset(-u * 2.2f, 0f), strokeWidth = u * 1.8f, cap = StrokeCap.Round)
                drawLine(armor, Offset(u * 1.6f, -u * 6.5f), Offset(u * 2.2f, 0f), strokeWidth = u * 1.8f, cap = StrokeCap.Round)
                drawRoundRect(armor, Offset(-u * 3.8f, -u * 15f), Size(u * 7.6f, u * 9f), CornerRadius(u * 1.4f, u * 1.4f))
                drawRoundRect(trim.copy(alpha = alpha), Offset(-u * 3.8f, -u * 15f), Size(u * 7.6f, u * 1.2f), CornerRadius(u * 0.6f, u * 0.6f))
                // Crystal core
                val core = Path().apply {
                    moveTo(0f, -u * 13f); lineTo(u * 1.6f, -u * 10.5f); lineTo(0f, -u * 8f); lineTo(-u * 1.6f, -u * 10.5f); close()
                }
                drawPath(core, trim.copy(alpha = alpha))
                // Helmet with horns
                drawCircle(armor, radius = u * 2.7f, center = Offset(0f, -u * 17.5f))
                val hornL = Path().apply { moveTo(-u * 2.2f, -u * 19.4f); quadraticTo(-u * 5f, -u * 20.5f, -u * 5.4f, -u * 17.6f); lineTo(-u * 2.6f, -u * 18.2f); close() }
                val hornR = Path().apply { moveTo(u * 2.2f, -u * 19.4f); quadraticTo(u * 5f, -u * 20.5f, u * 5.4f, -u * 17.6f); lineTo(u * 2.6f, -u * 18.2f); close() }
                drawPath(hornL, trim.copy(alpha = alpha)); drawPath(hornR, trim.copy(alpha = alpha))
                drawLine(trim.copy(alpha = alpha), Offset(-u * 1.6f, -u * 17.4f), Offset(u * 1.6f, -u * 17.4f), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
                if (family == EnemyFamily.GUARDIAN) {
                    // Crown spikes
                    listOf(-1.6f, 0f, 1.6f).forEach { sx ->
                        drawLine(Color(0xFFFBBF24).copy(alpha = alpha), Offset(u * sx, -u * 20f), Offset(u * sx, -u * 22f), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
                    }
                }
                // Greatsword toward hero
                drawLine(armor, Offset(-u * 3.4f, -u * 13f), Offset(-u * 6f, -u * 15f), strokeWidth = u * 1.6f, cap = StrokeCap.Round)
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 6f, -u * 15f), Offset(-u * 11f, -u * 19f), strokeWidth = u * 1.1f, cap = StrokeCap.Round)
            }
            EnemyFamily.FROST -> {
                val ice = Color(0xFF0E7490).copy(alpha = alpha)
                val iceLight = Color(0xFFA5F3FC).copy(alpha = alpha)
                drawRoundRect(ice, Offset(-u * 5f, -u * 13f), Size(u * 10f, u * 9f), CornerRadius(u * 2f, u * 2f))
                drawCircle(ice, radius = u * 3.2f, center = Offset(0f, -u * 15.5f))
                // Ice spikes
                listOf(-3.4f to -18.6f, 0f to -19.8f, 3.4f to -18.6f).forEach { (sx, sy) ->
                    val spike = Path().apply {
                        moveTo(u * (sx - 1.1f), u * (sy + 2.4f)); lineTo(u * sx, u * sy); lineTo(u * (sx + 1.1f), u * (sy + 2.4f)); close()
                    }
                    drawPath(spike, iceLight)
                }
                drawCircle(iceLight, radius = u * 0.6f, center = Offset(-u * 1.3f, -u * 15.8f))
                drawCircle(iceLight, radius = u * 0.6f, center = Offset(u * 1.3f, -u * 15.8f))
                // Massive arms
                drawLine(ice, Offset(-u * 5f, -u * 11f), Offset(-u * 8f, -u * 5f), strokeWidth = u * 2.6f, cap = StrokeCap.Round)
                drawLine(ice, Offset(u * 5f, -u * 11f), Offset(u * 8f, -u * 5f), strokeWidth = u * 2.6f, cap = StrokeCap.Round)
                drawLine(ice, Offset(-u * 2.4f, -u * 4f), Offset(-u * 2.8f, 0f), strokeWidth = u * 2.2f, cap = StrokeCap.Round)
                drawLine(ice, Offset(u * 2.4f, -u * 4f), Offset(u * 2.8f, 0f), strokeWidth = u * 2.2f, cap = StrokeCap.Round)
                val core = Path().apply {
                    moveTo(0f, -u * 11.4f); lineTo(u * 1.8f, -u * 8.8f); lineTo(0f, -u * 6.2f); lineTo(-u * 1.8f, -u * 8.8f); close()
                }
                drawPath(core, iceLight)
            }
            EnemyFamily.DRAKE -> {
                val body = Color(0xFF1E3A8A).copy(alpha = alpha)
                val wing = Color(0xFF3B82F6).copy(alpha = alpha)
                // Wing
                val wingPath = Path().apply {
                    moveTo(u * 1f, -u * 12f); quadraticTo(u * 8f, -u * 20f, u * 11f, -u * 13f)
                    quadraticTo(u * 6f, -u * 13.4f, u * 3f, -u * 9.6f); close()
                }
                drawPath(wingPath, wing)
                // Body + neck/head toward hero
                drawRoundRect(body, Offset(-u * 4f, -u * 10f), Size(u * 10f, u * 5.4f), CornerRadius(u * 2.4f, u * 2.4f))
                val neck = Path().apply {
                    moveTo(-u * 3f, -u * 10f); lineTo(-u * 8f, -u * 13f); lineTo(-u * 9.6f, -u * 11f); lineTo(-u * 4.4f, -u * 7.6f); close()
                }
                drawPath(neck, body)
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 0.55f, center = Offset(-u * 7.4f, -u * 11.8f))
                // Horns
                drawLine(Color(0xFFE2E8F0).copy(alpha = alpha), Offset(-u * 6.6f, -u * 13f), Offset(-u * 5.6f, -u * 15.4f), strokeWidth = u * 0.7f, cap = StrokeCap.Round)
                // Tail with lightning tip
                drawLine(body, Offset(u * 6f, -u * 8f), Offset(u * 10.5f, -u * 10.5f), strokeWidth = u * 1.8f, cap = StrokeCap.Round)
                val bolt = Path().apply {
                    moveTo(u * 10.5f, -u * 13f); lineTo(u * 9.6f, -u * 10.6f); lineTo(u * 10.8f, -u * 10.6f); lineTo(u * 9.8f, -u * 8.4f); lineTo(u * 11.8f, -u * 11.2f); lineTo(u * 10.8f, -u * 11.2f); close()
                }
                drawPath(bolt, Color(0xFFFDE68A).copy(alpha = alpha))
                listOf(-2.4f, 3.4f).forEach { lx ->
                    drawLine(body, Offset(u * lx, -u * 4.8f), Offset(u * lx, 0f), strokeWidth = u * 1.5f, cap = StrokeCap.Round)
                }
            }
            EnemyFamily.SENTINEL -> {
                val stone = Color(0xFF57534E).copy(alpha = alpha)
                // Pillar body
                drawRoundRect(stone, Offset(-u * 3.2f, -u * 14f), Size(u * 6.4f, u * 14f), CornerRadius(u * 1f, u * 1f))
                drawRoundRect(stone, Offset(-u * 4.4f, -u * 15.6f), Size(u * 8.8f, u * 2f), CornerRadius(u * 0.8f, u * 0.8f))
                // Beacon core
                drawCircle(EmberOrange.copy(alpha = alpha), radius = u * 2f, center = Offset(0f, -u * 10f))
                drawCircle(Color(0xFFFDE68A).copy(alpha = alpha), radius = u * 1f, center = Offset(0f, -u * 10f))
                // Cracks
                drawLine(Color.Black.copy(alpha = alpha * 0.6f), Offset(-u * 2f, -u * 6f), Offset(-u * 0.8f, -u * 3f), strokeWidth = u * 0.45f)
                drawLine(Color.Black.copy(alpha = alpha * 0.6f), Offset(u * 2.2f, -u * 13f), Offset(u * 1f, -u * 11f), strokeWidth = u * 0.45f)
                // Floating rune shards
                listOf(-6f to -12f, 6f to -9f).forEach { (sx, sy) ->
                    val shard = Path().apply {
                        moveTo(u * sx, u * (sy - 1.6f)); lineTo(u * (sx + 1.1f), u * sy); lineTo(u * sx, u * (sy + 1.6f)); lineTo(u * (sx - 1.1f), u * sy); close()
                    }
                    drawPath(shard, EmberOrange.copy(alpha = alpha))
                }
            }
        }
        if (burning && !down) {
            listOf(-3f to -12f, 0f to -14f, 3f to -11f).forEach { (fx, fy) ->
                val flame = Path().apply {
                    moveTo(u * fx, u * fy)
                    quadraticTo(u * (fx - 1.1f), u * (fy - 2.4f), u * fx, u * (fy - 4f))
                    quadraticTo(u * (fx + 1.1f), u * (fy - 2.4f), u * fx, u * fy)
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
// Area banner (World Map cards + header strip)
// ---------------------------------------------------------------------------

@Composable
fun AreaBanner(area: Area, highContrast: Boolean, modifier: Modifier = Modifier) {
    val palette = paletteFor(area.id, highContrast)
    Canvas(modifier = modifier.fillMaxWidth().height(64.dp).clip(RoundedCornerShape(10.dp))) {
        val w = size.width
        val h = size.height
        val groundY = h * 0.8f
        if (highContrast) {
            drawRect(Color.Black, size = size)
        } else {
            drawRect(Brush.verticalGradient(listOf(palette.skyTop, palette.skyBottom)), size = Size(w, groundY))
        }
        drawRect(palette.ground, Offset(0f, groundY), Size(w, h - groundY))
        drawLine(palette.accent, Offset(0f, groundY), Offset(w, groundY), strokeWidth = 2f)
        drawAreaBackdrop(area.id, palette, groundY, highContrast)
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
                    val px = c.x + (r * kotlin.math.cos(a)).toFloat()
                    val py = c.y + (r * kotlin.math.sin(a)).toFloat()
                    if (i == 0) p.moveTo(px, py) else p.lineTo(px, py)
                }
                p.close()
                drawPath(p, Color(0xFFFDE68A))
            }
        }
    }
}
