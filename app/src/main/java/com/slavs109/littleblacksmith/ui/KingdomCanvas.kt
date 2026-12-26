package com.slavs109.littleblacksmith.ui

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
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
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.Season
import kotlin.math.cos
import kotlin.math.sin

private data class HitBox(val id: BuildingId, val l: Float, val t: Float, val r: Float, val b: Float)

@Composable
fun KingdomDiorama(state: GameState, modifier: Modifier = Modifier, selected: BuildingId? = null, onSelect: (BuildingId) -> Unit = {}) {
    val motion = !state.settings.reducedMotion
    val transition = rememberInfiniteTransition(label = "sky")
    val drift by transition.animateFloat(
        initialValue = 0f,
        targetValue = if (motion) 1f else 0f,
        animationSpec =
        infiniteRepeatable(
            animation = tween(if (motion) 16000 else 1, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "drift"
    )
    val flutter by transition.animateFloat(
        initialValue = 0f,
        targetValue = if (motion) 1f else 0.35f,
        animationSpec =
        infiniteRepeatable(
            animation = tween(if (motion) 1800 else 1, easing = LinearEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "flutter"
    )
    Canvas(
        modifier =
        modifier
            .fillMaxWidth()
            .height(328.dp)
            .pointerInput(state.buildings) {
                detectTapGestures { tap ->
                    val hit =
                        buildingHits().firstOrNull { box ->
                            tap.x in (box.l * size.width)..(box.r * size.width) &&
                                tap.y in (box.t * size.height)..(box.b * size.height)
                        }
                    if (hit != null) onSelect(hit.id)
                }
            }
    ) {
        val s = size.width / 360f
        drawAtmosphere(state.season, drift, motion)
        drawRidges(state.season)
        drawClouds(state.season, drift, motion, s)
        drawGodRays(state.season)
        drawGround(state.season)
        drawStreamAndBridge(s)
        drawRoad(s)
        drawForest(state.season, s)
        drawFarmstead(state.buildingLevel(BuildingId.FARMSTEAD), state.season, s)
        drawMill(state.buildingLevel(BuildingId.LUMBER_MILL), drift, motion, s)
        drawKeep(state.buildingLevel(BuildingId.KEEP), flutter, s)
        drawForge(state.buildingLevel(BuildingId.FORGE), drift, motion, s)
        drawMarket(state.buildingLevel(BuildingId.MARKET), flutter, s)
        drawBarracks(state.buildingLevel(BuildingId.BARRACKS), s)
        drawGranary(state.buildingLevel(BuildingId.GRANARY), s)
        drawWeather(state.season, drift, motion, s)
        drawVignette()
        drawRect(Lantern.copy(alpha = 0.55f), style = Stroke(width = 3f * s))
        selected?.let { highlightBuilding(it) }
    }
}

private fun buildingHits(): List<HitBox> = listOf(
    HitBox(BuildingId.FARMSTEAD, 0.00f, 0.52f, 0.30f, 0.92f),
    HitBox(BuildingId.LUMBER_MILL, 0.18f, 0.46f, 0.38f, 0.78f),
    HitBox(BuildingId.KEEP, 0.34f, 0.22f, 0.64f, 0.84f),
    HitBox(BuildingId.FORGE, 0.62f, 0.50f, 0.84f, 0.86f),
    HitBox(BuildingId.MARKET, 0.78f, 0.50f, 1.00f, 0.84f),
    HitBox(BuildingId.BARRACKS, 0.00f, 0.78f, 0.24f, 1.00f),
    HitBox(BuildingId.GRANARY, 0.48f, 0.72f, 0.66f, 0.98f)
)

private fun DrawScope.drawAtmosphere(season: Season, drift: Float, motion: Boolean) {
    val top =
        when (season) {
            Season.SPRING -> Color(0xFF2A1C1A)
            Season.SUMMER -> Color(0xFF241610)
            Season.AUTUMN -> Color(0xFF2C1810)
            Season.WINTER -> Color(0xFF12161C)
        }
    val horizon =
        when (season) {
            Season.SPRING -> Color(0xFFC45A32)
            Season.SUMMER -> Color(0xFFE0A04A)
            Season.AUTUMN -> Color(0xFFD4682E)
            Season.WINTER -> Color(0xFF3A4654)
        }
    drawRect(Brush.verticalGradient(listOf(top, horizon, Color(0xFF1A1410))))
    val sun = Offset(size.width * 0.78f, size.height * 0.18f)
    val core = if (season == Season.WINTER) Color(0xFFD5DEE8) else Color(0xFFFFE0A0)
    val glow = if (season == Season.WINTER) Color(0x66A8B8C8) else Color(0x88E08A3A)
    drawCircle(glow, radius = size.minDimension * 0.20f, center = sun)
    drawCircle(core, radius = size.minDimension * 0.075f, center = sun)
    if (motion) {
        val pulse = 0.16f + 0.06f * sin(drift * Math.PI * 2).toFloat()
        drawCircle(glow.copy(alpha = pulse), radius = size.minDimension * 0.28f, center = sun)
    }
}

private fun DrawScope.drawGodRays(season: Season) {
    if (season == Season.WINTER) return
    val origin = Offset(size.width * 0.78f, size.height * 0.18f)
    for (i in 0..5) {
        val spread = 0.18f + i * 0.07f
        val ray =
            Path().apply {
                moveTo(origin.x, origin.y)
                lineTo(size.width * (0.18f + i * 0.08f), size.height * (0.62f + spread * 0.1f))
                lineTo(size.width * (0.28f + i * 0.08f), size.height * (0.70f + spread * 0.08f))
                close()
            }
        drawPath(ray, Color(0x22E0A04A))
    }
}

private fun DrawScope.drawRidges(season: Season) {
    val far = if (season == Season.WINTER) Color(0xFF2A3038) else Color(0xFF1A1410)
    val near = if (season == Season.WINTER) Color(0xFF3A424C) else Color(0xFF2A221C)
    drawPath(
        Path().apply {
            moveTo(0f, size.height * 0.48f)
            lineTo(size.width * 0.10f, size.height * 0.30f)
            lineTo(size.width * 0.20f, size.height * 0.42f)
            lineTo(size.width * 0.34f, size.height * 0.20f)
            lineTo(size.width * 0.48f, size.height * 0.38f)
            lineTo(size.width * 0.62f, size.height * 0.18f)
            lineTo(size.width * 0.78f, size.height * 0.34f)
            lineTo(size.width * 0.90f, size.height * 0.24f)
            lineTo(size.width, size.height * 0.36f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        },
        far
    )
    if (season == Season.WINTER) {
        drawPath(
            Path().apply {
                moveTo(size.width * 0.30f, size.height * 0.26f)
                lineTo(size.width * 0.34f, size.height * 0.20f)
                lineTo(size.width * 0.39f, size.height * 0.28f)
                close()
            },
            Color(0xFFD5DEE8)
        )
    }
    drawPath(
        Path().apply {
            moveTo(0f, size.height * 0.56f)
            quadraticTo(size.width * 0.22f, size.height * 0.42f, size.width * 0.40f, size.height * 0.54f)
            quadraticTo(size.width * 0.62f, size.height * 0.68f, size.width * 0.82f, size.height * 0.48f)
            quadraticTo(size.width * 0.92f, size.height * 0.42f, size.width, size.height * 0.52f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        },
        near
    )
}

private fun DrawScope.drawClouds(season: Season, drift: Float, motion: Boolean, s: Float) {
    val cloud = if (season == Season.WINTER) Color(0xAA6A7380) else Color(0xAA3A2820)
    val rim = if (season == Season.WINTER) Color(0x66C9D4E0) else Color(0x66C46A3A)
    fun puff(x: Float, y: Float, scale: Float) {
        val ox = if (motion) ((x + drift * size.width * 0.16f) % (size.width + 90f)) - 40f else x
        drawOval(cloud, Offset(ox, y), Size(54f * scale * s, 18f * scale * s))
        drawOval(rim, Offset(ox + 8f * s, y - 4f * s), Size(28f * scale * s, 10f * scale * s))
    }
    puff(size.width * 0.12f, size.height * 0.12f, 1.2f)
    puff(size.width * 0.40f, size.height * 0.08f, 1.0f)
    puff(size.width * 0.62f, size.height * 0.16f, 0.85f)
}

private fun DrawScope.drawGround(season: Season) {
    val earth =
        when (season) {
            Season.SPRING -> Color(0xFF2E3428)
            Season.SUMMER -> Color(0xFF323024)
            Season.AUTUMN -> Color(0xFF3A2A1C)
            Season.WINTER -> Color(0xFF4A525A)
        }
    drawPath(
        Path().apply {
            moveTo(0f, size.height * 0.58f)
            quadraticTo(size.width * 0.28f, size.height * 0.50f, size.width * 0.52f, size.height * 0.60f)
            quadraticTo(size.width * 0.78f, size.height * 0.70f, size.width, size.height * 0.56f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        },
        earth
    )
    drawRect(Color(0xFF1C1612), Offset(0f, size.height * 0.88f), Size(size.width, size.height * 0.12f))
    for (i in 0..5) {
        val y = size.height * (0.64f + i * 0.04f)
        drawLine(Color(0x332A1C12), Offset(0f, y), Offset(size.width, y + 8f), 2.4f)
    }
}

private fun DrawScope.drawStreamAndBridge(s: Float) {
    val stream =
        Path().apply {
            moveTo(size.width * 0.06f, size.height * 0.70f)
            quadraticTo(size.width * 0.26f, size.height * 0.80f, size.width * 0.46f, size.height * 0.74f)
            quadraticTo(size.width * 0.64f, size.height * 0.68f, size.width * 0.80f, size.height * 0.80f)
        }
    drawPath(stream, Color(0xFF2A3A42), style = Stroke(width = 16f * s, cap = StrokeCap.Round))
    drawPath(stream, Color(0x664A6A72), style = Stroke(width = 6f * s, cap = StrokeCap.Round))
    val bx = size.width * 0.42f
    val by = size.height * 0.73f
    drawRoundRect(Color(0xFF6A5844), Offset(bx, by), Size(52f * s, 12f * s), CornerRadius(3f, 3f))
    drawRect(Color(0xFF3A2C20), Offset(bx + 4f * s, by + 10f * s), Size(6f * s, 14f * s))
    drawRect(Color(0xFF3A2C20), Offset(bx + 40f * s, by + 10f * s), Size(6f * s, 14f * s))
}

private fun DrawScope.drawRoad(s: Float) {
    val road =
        Path().apply {
            moveTo(size.width * 0.46f, size.height)
            quadraticTo(size.width * 0.48f, size.height * 0.82f, size.width * 0.50f, size.height * 0.74f)
            lineTo(size.width * 0.58f, size.height * 0.74f)
            quadraticTo(size.width * 0.56f, size.height * 0.84f, size.width * 0.58f, size.height)
            close()
        }
    drawPath(road, Color(0xFF6A5640))
    for (i in 0..8) {
        val y = size.height * (0.78f + i * 0.024f)
        drawCircle(Color(0xFF8A7354), radius = 2.4f * s, center = Offset(size.width * 0.52f, y))
    }
}

private fun DrawScope.drawForest(season: Season, s: Float) {
    val leaf =
        when (season) {
            Season.WINTER -> Color(0xFF3A4240)
            Season.AUTUMN -> Color(0xFF5A2E1C)
            Season.SPRING -> Color(0xFF243028)
            Season.SUMMER -> Color(0xFF1E2820)
        }
    fun pine(x: Float, y: Float, scale: Float) {
        drawRect(Color(0xFF3A2418), Offset(x - 3f * s * scale, y), Size(6f * s * scale, 18f * s * scale))
        drawPath(
            Path().apply {
                moveTo(x, y - 28f * s * scale)
                lineTo(x + 14f * s * scale, y + 2f * s * scale)
                lineTo(x - 14f * s * scale, y + 2f * s * scale)
                close()
            },
            leaf
        )
        drawPath(
            Path().apply {
                moveTo(x, y - 16f * s * scale)
                lineTo(x + 12f * s * scale, y + 8f * s * scale)
                lineTo(x - 12f * s * scale, y + 8f * s * scale)
                close()
            },
            leaf.copy(alpha = 0.92f)
        )
    }
    pine(size.width * 0.06f, size.height * 0.58f, 1.25f)
    pine(size.width * 0.14f, size.height * 0.62f, 1.0f)
    pine(size.width * 0.92f, size.height * 0.56f, 1.35f)
    pine(size.width * 0.84f, size.height * 0.62f, 0.95f)
    pine(size.width * 0.32f, size.height * 0.54f, 0.8f)
}

private fun DrawScope.drawFarmstead(level: Int, season: Season, s: Float) {
    val crop =
        when (season) {
            Season.WINTER -> Color(0xFF8A9094)
            Season.AUTUMN -> Color(0xFFB8862A)
            else -> Color(0xFF8A7430)
        }
    for (row in 0 until (5 + level / 2)) {
        val y = size.height * 0.74f + row * 7f * s
        drawRoundRect(crop, Offset(10f * s, y), Size((88f + level * 3f) * s, 4.5f * s), CornerRadius(2f, 2f))
    }
    val houseH = (42f + level * 3f) * s
    val top = size.height * 0.70f - houseH
    val left = 22f * s
    drawRect(Color(0xFF5A3424), Offset(left, top), Size((52f + level * 2f) * s, houseH))
    drawRect(Color(0xFF3A2218), Offset(left, top), Size(8f * s, houseH))
    drawPath(
        Path().apply {
            moveTo(left - 8f * s, top)
            lineTo(left + 28f * s, top - 22f * s - level)
            lineTo(left + 62f * s + level, top)
            close()
        },
        Color(0xFF8A6230)
    )
    drawRect(Color(0xFFE0A04A), Offset(left + 18f * s, top + 14f * s), Size(9f * s, 10f * s))
    drawRect(ForestDeep, Offset(left + 16f * s, top + houseH - 18f * s), Size(14f * s, 18f * s))
}

private fun DrawScope.drawMill(level: Int, drift: Float, motion: Boolean, s: Float) {
    val x = size.width * 0.22f
    val h = (58f + level * 4f) * s
    val base = size.height * 0.72f
    drawRect(Color(0xFF4A3220), Offset(x, base - h), Size((40f + level * 2f) * s, h))
    drawRect(Color(0xFF2E2016), Offset(x, base - h), Size(7f * s, h))
    val hub = Offset(x + 48f * s, base - h + 12f * s)
    drawCircle(Color(0xFFC4A878), radius = (18f + level) * s, center = hub, style = Stroke(width = 3.2f * s))
    val angle = if (motion) drift * Math.PI * 2 else 0.55
    for (i in 0 until 8) {
        val a = angle + i * Math.PI / 4
        val reach = (22f + level) * s
        drawLine(
            Color(0xFF2A2118),
            hub,
            Offset(hub.x + (cos(a) * reach).toFloat(), hub.y + (sin(a) * reach).toFloat()),
            3.2f * s,
            StrokeCap.Round
        )
    }
    drawCircle(Clay, radius = 4.5f * s, center = hub)
    for (i in 0 until (2 + level / 2)) {
        drawRoundRect(
            Color(0xFF6A4A28),
            Offset(x - 6f * s, base - 8f * s - i * 7f * s),
            Size(24f * s, 5.5f * s),
            CornerRadius(2f, 2f)
        )
    }
}

private fun DrawScope.drawKeep(level: Int, flutter: Float, s: Float) {
    val w = (96f + level * 4f) * s
    val h = (118f + level * 6f) * s
    val left = size.width * 0.38f
    val base = size.height * 0.80f
    val top = base - h
    drawRect(Color(0xFF2C2824), Offset(left, top), Size(w, h))
    drawRect(Color(0xFF1A1614), Offset(left, top), Size(12f * s, h))
    drawRect(Color(0xFF4A443C), Offset(left + w - 10f * s, top), Size(10f * s, h))
    for (row in 0..8) {
        val y = top + row * (h / 9f)
        drawLine(Color(0x552A2118), Offset(left, y), Offset(left + w, y), 1.6f * s)
        val shift = if (row % 2 == 0) 0f else 10f * s
        for (col in 0..4) {
            val x = left + 14f * s + col * 16f * s + shift
            if (x < left + w - 8f * s) {
                drawLine(Color(0x332A2118), Offset(x, y), Offset(x, y + h / 9f), 1.2f * s)
            }
        }
    }
    for (i in 0 until 7) {
        drawRect(Color(0xFF4A4640), Offset(left + i * (w / 7f), top - 10f * s), Size(9f * s, 12f * s))
    }
    val windows = 3 + level / 2
    for (i in 0 until windows) {
        val wx = left + 18f * s + (i % 3) * 22f * s
        val wy = top + 20f * s + (i / 3) * 26f * s
        drawRoundRect(Color(0xFF1A1410), Offset(wx, wy), Size(12f * s, 16f * s), CornerRadius(6f * s, 6f * s))
        drawRoundRect(Color(0xFFE0A04A), Offset(wx + 2f * s, wy + 2f * s), Size(8f * s, 12f * s), CornerRadius(4f * s, 4f * s))
    }
    drawRoundRect(ForestDeep, Offset(left + w / 2f - 14f * s, base - 34f * s), Size(28f * s, 34f * s), CornerRadius(12f * s, 12f * s))
    drawPath(
        Path().apply {
            moveTo(left - 8f * s, top)
            lineTo(left + w / 2f, top - 28f * s - level)
            lineTo(left + w + 8f * s, top)
            close()
        },
        Clay
    )
    if (level >= 3) {
        drawRect(Color(0xFF3E3A36), Offset(left - 20f * s, top + 30f * s), Size(20f * s, h - 30f * s))
        drawRect(Color(0xFF3E3A36), Offset(left + w, top + 30f * s), Size(20f * s, h - 30f * s))
        drawRect(Color(0xFFE0A04A), Offset(left - 14f * s, top + 44f * s), Size(8f * s, 10f * s))
        drawRect(Color(0xFFE0A04A), Offset(left + w + 6f * s, top + 44f * s), Size(8f * s, 10f * s))
    }
    val poleX = left + w / 2f
    drawRect(Lantern, Offset(poleX - 1.6f * s, top - 54f * s - level), Size(3.2f * s, 26f * s))
    val wave = (12f + flutter * 7f) * s
    drawPath(
        Path().apply {
            moveTo(poleX + 2f * s, top - 52f * s - level)
            lineTo(poleX + 2f * s + wave, top - 44f * s - level)
            lineTo(poleX + 2f * s, top - 36f * s - level)
            close()
        },
        Oxblood
    )
}

private fun DrawScope.drawForge(level: Int, drift: Float, motion: Boolean, s: Float) {
    val x = size.width * 0.64f
    val h = (50f + level * 3f) * s
    val base = size.height * 0.78f
    drawRect(Color(0xFF2A2420), Offset(x, base - h), Size((60f + level * 2f) * s, h))
    drawRect(Color(0xFF1A1614), Offset(x + 44f * s, base - h - 26f * s), Size(14f * s, 26f * s))
    val glow = if (motion) 0.50f + 0.28f * sin(drift * Math.PI * 2).toFloat() else 0.72f
    drawCircle(Color(0xFFFF8A2A).copy(alpha = glow), radius = (18f + level) * s, center = Offset(x + 24f * s, base - 16f * s))
    drawCircle(Color(0xFFFFE08A).copy(alpha = glow), radius = 8f * s, center = Offset(x + 24f * s, base - 16f * s))
    drawRect(Color(0xFF1A1410), Offset(x + 10f * s, base - 28f * s), Size(28f * s, 16f * s))
    val smokeCount = if (motion) 6 else 3
    for (i in 0 until smokeCount) {
        val sx = x + 50f * s + sin((drift + i) * 5f) * 5f * s
        val sy = base - h - 28f * s - ((drift * 46f + i * 10f) % 32f) * s
        drawCircle(Color(0x66C8C0B4), radius = (5f + i) * s, center = Offset(sx, sy))
    }
    if (motion) {
        for (i in 0..5) {
            val ex = x + 16f * s + ((drift * 30f + i * 7f) % 22f) * s
            val ey = base - 20f * s - ((drift * 24f + i * 5f) % 18f) * s
            drawCircle(Color(0xFFFFC46A), radius = 1.8f * s, center = Offset(ex, ey))
        }
    }
}

private fun DrawScope.drawMarket(level: Int, flutter: Float, s: Float) {
    val x = size.width * 0.80f
    val stripe = 9f * s
    val awningY = size.height * 0.58f + flutter * 2f * s
    for (i in 0 until 6) {
        drawRect(if (i % 2 == 0) Lantern else Clay, Offset(x + i * stripe, awningY), Size(stripe, 14f * s))
    }
    drawRect(Color(0xFF3A2C22), Offset(x + 4f * s, size.height * 0.70f), Size((46f + level) * s, (32f + level) * s))
    drawRect(Clay, Offset(x + 12f * s, size.height * 0.68f), Size(11f * s, 11f * s))
    drawRect(Lantern, Offset(x + 30f * s, size.height * 0.68f), Size(11f * s, 11f * s))
}

private fun DrawScope.drawBarracks(level: Int, s: Float) {
    val h = (40f + level * 3f) * s
    val top = size.height * 0.82f - h
    val left = size.width * 0.04f
    drawRect(Color(0xFF2A2420), Offset(left, top), Size((50f + level * 2f) * s, h))
    drawRect(Color(0xFFE0A04A), Offset(left + 8f * s, top + 10f * s), Size(9f * s, 11f * s))
    drawLine(Cream, Offset(left + 28f * s, top + 8f * s), Offset(left + 28f * s, top + 26f * s), 2.2f * s)
    drawPath(
        Path().apply {
            moveTo(left + 36f * s, top + 8f * s)
            lineTo(left + 48f * s, top + 14f * s)
            lineTo(left + 36f * s, top + 20f * s)
            close()
        },
        Oxblood
    )
}

private fun DrawScope.drawGranary(level: Int, s: Float) {
    val left = size.width * 0.52f
    val base = size.height * 0.90f
    val h = (36f + level * 2f) * s
    val w = (28f + level) * s
    drawRoundRect(Color(0xFF6A5434), Offset(left, base - h), Size(w, h), CornerRadius(8f * s, 8f * s))
    drawRect(Color(0xFF4A3A24), Offset(left, base - h), Size(6f * s, h))
    drawPath(
        Path().apply {
            moveTo(left - 4f * s, base - h)
            lineTo(left + w / 2f, base - h - 14f * s)
            lineTo(left + w + 4f * s, base - h)
            close()
        },
        Clay
    )
    drawRect(Color(0xFF1A1410), Offset(left + w / 2f - 5f * s, base - 16f * s), Size(10f * s, 16f * s))
    drawRect(Color(0xFFE0A04A), Offset(left + 8f * s, base - h + 10f * s), Size(7f * s, 8f * s))
}

private fun DrawScope.drawWeather(season: Season, drift: Float, motion: Boolean, s: Float) {
    val count = if (motion) 26 else 14
    for (i in 0 until count) {
        val seed = i * 97 + 13
        val x = ((seed * 37) % size.width.toInt().coerceAtLeast(1)).toFloat()
        val yBase = ((seed * 53) % (size.height * 0.62f).toInt().coerceAtLeast(1)).toFloat()
        val y = if (motion) (yBase + drift * size.height * (0.25f + (i % 5) * 0.04f)) % (size.height * 0.64f) else yBase
        when (season) {
            Season.SPRING -> drawCircle(Color(0x66E0A04A), radius = 1.8f * s, center = Offset(x, y))
            Season.SUMMER -> drawCircle(Color(0x55FFE08A), radius = 1.6f * s, center = Offset(x, y * 0.7f))
            Season.AUTUMN -> drawAsh(Offset(x, y), s)
            Season.WINTER -> drawCircle(Color.White.copy(alpha = 0.85f), radius = (2.2f + (i % 3)) * s, center = Offset(x, y))
        }
    }
}

private fun DrawScope.drawAsh(center: Offset, s: Float) {
    drawCircle(Color(0x88C46A3A), radius = 1.6f * s, center = center)
}

private fun DrawScope.drawVignette() {
    drawRect(
        Brush.radialGradient(
            colors = listOf(Color.Transparent, Color(0xCC0A0806)),
            center = Offset(size.width / 2f, size.height / 2.2f),
            radius = size.maxDimension * 0.70f
        )
    )
}

private fun DrawScope.highlightBuilding(id: BuildingId) {
    val box = buildingHits().first { it.id == id }
    drawRoundRect(
        Lantern,
        Offset(box.l * size.width, box.t * size.height),
        Size((box.r - box.l) * size.width, (box.b - box.t) * size.height),
        CornerRadius(10f, 10f),
        style = Stroke(width = 3.5f)
    )
}
