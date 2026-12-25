package com.slavs109.littleblacksmith.ui

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.Season
import kotlin.math.sin

@Composable
fun KingdomDiorama(state: GameState, modifier: Modifier = Modifier) {
    val motion = !state.settings.reducedMotion
    val transition = rememberInfiniteTransition(label = "sky")
    val drift by transition.animateFloat(
        initialValue = 0f,
        targetValue = if (motion) 1f else 0f,
        animationSpec =
        infiniteRepeatable(
            animation = tween(if (motion) 14000 else 1, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "drift"
    )
    Canvas(
        modifier =
        modifier
            .fillMaxWidth()
            .height(248.dp)
    ) {
        drawSky(state.season)
        drawCelestial(state.season)
        drawDistantHills(state.season)
        drawWeather(state.season, drift, motion)
        drawGround(state.season)
        drawTrees(state.season)
        drawFarm(state.buildingLevel(BuildingId.FARMSTEAD), state.season)
        drawMill(state.buildingLevel(BuildingId.LUMBER_MILL), drift, motion)
        drawKeep(state.buildingLevel(BuildingId.KEEP))
        drawForge(state.buildingLevel(BuildingId.FORGE), drift, motion)
        drawMarket(state.buildingLevel(BuildingId.MARKET))
        drawBarracks(state.buildingLevel(BuildingId.BARRACKS))
        drawGranary(state.buildingLevel(BuildingId.GRANARY))
        drawPath()
    }
}

private fun DrawScope.drawSky(season: Season) {
    val top =
        when (season) {
            Season.SPRING -> Color(0xFF6FA0C8)
            Season.SUMMER -> Color(0xFF3E86B8)
            Season.AUTUMN -> Color(0xFFD0894A)
            Season.WINTER -> Color(0xFF7E93A8)
        }
    val bottom =
        when (season) {
            Season.SPRING -> Color(0xFFE4F0C8)
            Season.SUMMER -> Color(0xFFF6DC96)
            Season.AUTUMN -> Color(0xFFF0D2A0)
            Season.WINTER -> Color(0xFFE4EBF1)
        }
    drawRect(Brush.verticalGradient(listOf(top, bottom)))
}

private fun DrawScope.drawCelestial(season: Season) {
    val sun =
        when (season) {
            Season.WINTER -> Color(0xFFE8EEF4)
            Season.AUTUMN -> Color(0xFFFFC46B)
            else -> Color(0xFFFFE08A)
        }
    drawCircle(sun, radius = size.minDimension * 0.08f, center = Offset(size.width * 0.82f, size.height * 0.16f))
}

private fun DrawScope.drawDistantHills(season: Season) {
    val far =
        when (season) {
            Season.WINTER -> Color(0xFFB7C6D1)
            Season.AUTUMN -> Color(0xFFB08958)
            else -> Color(0xFF6E9A62)
        }
    val path =
        Path().apply {
            moveTo(0f, size.height * 0.48f)
            quadraticTo(size.width * 0.2f, size.height * 0.34f, size.width * 0.42f, size.height * 0.46f)
            quadraticTo(size.width * 0.7f, size.height * 0.58f, size.width, size.height * 0.40f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        }
    drawPath(path, far)
}

private fun DrawScope.drawGround(season: Season) {
    val grass =
        when (season) {
            Season.SPRING -> Color(0xFF4E8A45)
            Season.SUMMER -> Color(0xFF3C7A38)
            Season.AUTUMN -> Color(0xFF8C6A30)
            Season.WINTER -> Color(0xFFD5DEE4)
        }
    val path =
        Path().apply {
            moveTo(0f, size.height * 0.58f)
            quadraticTo(size.width * 0.3f, size.height * 0.50f, size.width * 0.55f, size.height * 0.60f)
            quadraticTo(size.width * 0.8f, size.height * 0.68f, size.width, size.height * 0.56f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        }
    drawPath(path, grass)
}

private fun DrawScope.drawWeather(season: Season, drift: Float, motion: Boolean) {
    val count = if (motion) 22 else 8
    for (i in 0 until count) {
        val x = ((i * 67) % size.width.toInt()).toFloat()
        val yBase = ((i * 37) % (size.height * 0.5f).toInt()).toFloat()
        val y = if (motion) (yBase + drift * size.height * 0.45f) % (size.height * 0.52f) else yBase
        when (season) {
            Season.SPRING -> drawCircle(Color(0xCCF3B6CF), radius = 4.2f, center = Offset(x, y))
            Season.SUMMER -> drawCircle(Color(0x88FFF1B8), radius = 3f, center = Offset(x, y * 0.45f))
            Season.AUTUMN -> drawOvalLeaf(Offset(x, y))
            Season.WINTER -> drawCircle(Color.White, radius = 3.4f, center = Offset(x, y))
        }
    }
}

private fun DrawScope.drawOvalLeaf(center: Offset) {
    drawCircle(Color(0xDDD06A2A), radius = 4.5f, center = center)
}

private fun DrawScope.drawTrees(season: Season) {
    val leaf =
        when (season) {
            Season.WINTER -> Color(0xFF8AA090)
            Season.AUTUMN -> Color(0xFFC46A2D)
            else -> Color(0xFF2F6A38)
        }
    fun tree(x: Float, y: Float, s: Float) {
        drawRect(Color(0xFF5A3A22), Offset(x - 3f * s, y), Size(6f * s, 18f * s))
        drawCircle(leaf, radius = 14f * s, center = Offset(x, y - 4f * s))
    }
    tree(size.width * 0.08f, size.height * 0.62f, 1.1f)
    tree(size.width * 0.16f, size.height * 0.66f, 0.9f)
    tree(size.width * 0.93f, size.height * 0.60f, 1.2f)
}

private fun DrawScope.drawPath() {
    val path =
        Path().apply {
            moveTo(size.width * 0.46f, size.height)
            quadraticTo(size.width * 0.50f, size.height * 0.78f, size.width * 0.52f, size.height * 0.70f)
            lineTo(size.width * 0.58f, size.height * 0.70f)
            quadraticTo(size.width * 0.56f, size.height * 0.80f, size.width * 0.54f, size.height)
            close()
        }
    drawPath(path, Color(0xFFC2A36B))
}

private fun DrawScope.drawKeep(level: Int) {
    val w = 78f + level * 6f
    val h = 92f + level * 8f
    val left = size.width * 0.40f
    val base = size.height * 0.78f
    val top = base - h
    drawRoundRect(Color(0xFF6A7680), Offset(left, top), Size(w, h), CornerRadius(4f, 4f))
    drawRect(ForestDeep, Offset(left + 28f, base - 28f), Size(20f, 28f))
    val windows = 2 + level / 2
    for (i in 0 until windows) {
        drawRoundRect(
            Lantern,
            Offset(left + 12f + (i % 3) * 18f, top + 16f + (i / 3) * 18f),
            Size(10f, 12f),
            CornerRadius(2f, 2f)
        )
    }
    val roof =
        Path().apply {
            moveTo(left - 8f, top)
            lineTo(left + w / 2f, top - 28f - level * 2f)
            lineTo(left + w + 8f, top)
            close()
        }
    drawPath(roof, Clay)
    drawRect(Lantern, Offset(left + w / 2f - 2f, top - 46f - level * 2f), Size(4f, 18f))
    drawRect(Clay, Offset(left + w / 2f + 2f, top - 44f - level * 2f), Size(16f, 10f))
    if (level >= 4) {
        drawRect(Color(0xFF6A7680), Offset(left - 16f, top + 24f), Size(16f, h - 24f))
        drawRect(Color(0xFF6A7680), Offset(left + w, top + 24f), Size(16f, h - 24f))
    }
}

private fun DrawScope.drawFarm(level: Int, season: Season) {
    val crop =
        when (season) {
            Season.WINTER -> Color(0xFFB7C4B0)
            Season.AUTUMN -> Color(0xFFD4A017)
            else -> Color(0xFF78B84A)
        }
    for (row in 0 until (3 + level / 2)) {
        drawRoundRect(
            crop,
            Offset(14f, size.height * 0.70f + row * 9f),
            Size(88f + level * 5f, 6f),
            CornerRadius(3f, 3f)
        )
    }
    val houseH = 28f + level * 3f
    drawRect(Color(0xFF8C4A32), Offset(22f, size.height * 0.68f - houseH), Size(40f + level * 2f, houseH))
    val roof =
        Path().apply {
            moveTo(16f, size.height * 0.68f - houseH)
            lineTo(42f + level, size.height * 0.60f - houseH)
            lineTo(68f + level * 2f, size.height * 0.68f - houseH)
            close()
        }
    drawPath(roof, Color(0xFF5A2E22))
}

private fun DrawScope.drawMill(level: Int, drift: Float, motion: Boolean) {
    val x = size.width * 0.24f
    val h = 48f + level * 4f
    drawRect(Color(0xFF6B4A2B), Offset(x, size.height * 0.72f - h), Size(34f + level * 2f, h))
    val hub = Offset(x + 40f, size.height * 0.72f - h + 8f)
    drawCircle(ParchmentDark, radius = 16f + level, center = hub)
    val angle = if (motion) drift * Math.PI * 2 else 0.4
    for (i in 0 until 4) {
        val a = angle + i * Math.PI / 2
        val dx = (kotlin.math.cos(a) * (18f + level)).toFloat()
        val dy = (kotlin.math.sin(a) * (18f + level)).toFloat()
        drawLine(Forest, hub, Offset(hub.x + dx, hub.y + dy), strokeWidth = 4f)
    }
}

private fun DrawScope.drawForge(level: Int, drift: Float, motion: Boolean) {
    val x = size.width * 0.68f
    val h = 40f + level * 3f
    drawRect(Color(0xFF3A3330), Offset(x, size.height * 0.74f - h), Size(52f + level * 3f, h))
    drawRect(Color(0xFF2A2422), Offset(x + 34f, size.height * 0.74f - h - 18f), Size(10f, 18f))
    val glow = if (motion) 0.45f + 0.3f * sin(drift * Math.PI * 2).toFloat() else 0.6f
    drawCircle(Color(0xFFFFB347).copy(alpha = glow), radius = 10f + level, center = Offset(x + 22f, size.height * 0.70f))
}

private fun DrawScope.drawMarket(level: Int) {
    val x = size.width * 0.80f
    drawRect(Lantern, Offset(x, size.height * 0.62f), Size(46f + level * 2f, 12f))
    drawRect(Parchment, Offset(x + 4f, size.height * 0.74f - 8f), Size(38f, 28f + level))
    drawRect(Clay, Offset(x + 10f, size.height * 0.70f), Size(10f, 10f))
}

private fun DrawScope.drawBarracks(level: Int) {
    val h = 30f + level * 3f
    drawRect(Forest, Offset(size.width * 0.07f, size.height * 0.78f - h), Size(40f + level * 3f, h))
    drawRect(Lantern, Offset(size.width * 0.09f, size.height * 0.74f - h), Size(8f, 8f))
}

private fun DrawScope.drawGranary(level: Int) {
    drawCircle(Color(0xFFD8C08A), radius = 16f + level * 1.5f, center = Offset(size.width * 0.60f, size.height * 0.76f))
    drawRect(Color(0xFF8C4A32), Offset(size.width * 0.57f, size.height * 0.70f), Size(18f, 10f))
}
