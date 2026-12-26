package com.slavs109.littleblacksmith.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.Stance

enum class HudIcon { GOLD, GRAIN, TIMBER, IRON, FOLK, MORALE }

enum class NavIcon { KEEP, SCROLL, MAP, SWORDS, BOOK }

@Composable
fun HudGlyph(icon: HudIcon, modifier: Modifier = Modifier, tint: Color = Ink) {
    Canvas(modifier.size(22.dp)) {
        when (icon) {
            HudIcon.GOLD -> drawCoin(tint)
            HudIcon.GRAIN -> drawWheat(tint)
            HudIcon.TIMBER -> drawLog(tint)
            HudIcon.IRON -> drawIngot(tint)
            HudIcon.FOLK -> drawVillager(tint)
            HudIcon.MORALE -> drawHeartBanner(tint)
        }
    }
}

@Composable
fun NavGlyph(icon: NavIcon, selected: Boolean, modifier: Modifier = Modifier) {
    val tint = if (selected) Lantern else Cream
    Canvas(modifier.size(26.dp)) {
        when (icon) {
            NavIcon.KEEP -> drawKeepIcon(tint)
            NavIcon.SCROLL -> drawScrollIcon(tint)
            NavIcon.MAP -> drawCompassIcon(tint)
            NavIcon.SWORDS -> drawSwordsIcon(tint)
            NavIcon.BOOK -> drawBookIcon(tint)
        }
    }
}

@Composable
fun StanceGlyph(stance: Stance, modifier: Modifier = Modifier, tint: Color = Forest) {
    Canvas(modifier.size(28.dp)) {
        when (stance) {
            Stance.SHIELD_WALL -> drawShield(tint)
            Stance.ARCHER_VOLLEY -> drawBow(tint)
            Stance.FLANKING_CHARGE -> drawLance(tint)
            Stance.RALLY -> drawHorn(tint)
        }
    }
}

@Composable
fun BuildingGlyph(id: BuildingId, modifier: Modifier = Modifier, size: Dp = 28.dp) {
    Canvas(modifier.size(size)) {
        when (id) {
            BuildingId.KEEP -> drawKeepIcon(Forest)
            BuildingId.FARMSTEAD -> drawWheat(Moss)
            BuildingId.LUMBER_MILL -> drawLog(Clay)
            BuildingId.FORGE -> drawAnvil(Clay)
            BuildingId.MARKET -> drawAwning(Lantern)
            BuildingId.BARRACKS -> drawShield(Forest)
            BuildingId.GRANARY -> drawGranaryIcon(ParchmentDark)
        }
    }
}

@Composable
fun GearGlyph(modifier: Modifier = Modifier, tint: Color = Lantern) {
    Canvas(modifier.size(22.dp)) {
        val c = Offset(size.width / 2f, size.height / 2f)
        val teeth =
            Path().apply {
                val outer = size.minDimension * 0.46f
                val inner = size.minDimension * 0.30f
                for (i in 0 until 8) {
                    val a0 = i * Math.PI / 4.0 - 0.18
                    val a1 = i * Math.PI / 4.0 + 0.18
                    val a2 = (i + 0.5) * Math.PI / 4.0
                    val p0 =
                        Offset(
                            c.x + (kotlin.math.cos(a0) * outer).toFloat(),
                            c.y + (kotlin.math.sin(a0) * outer).toFloat()
                        )
                    val p1 =
                        Offset(
                            c.x + (kotlin.math.cos(a1) * outer).toFloat(),
                            c.y + (kotlin.math.sin(a1) * outer).toFloat()
                        )
                    val p2 =
                        Offset(
                            c.x + (kotlin.math.cos(a2) * inner).toFloat(),
                            c.y + (kotlin.math.sin(a2) * inner).toFloat()
                        )
                    if (i == 0) moveTo(p0.x, p0.y) else lineTo(p0.x, p0.y)
                    lineTo(p1.x, p1.y)
                    lineTo(p2.x, p2.y)
                }
                close()
            }
        drawPath(teeth, tint)
        drawCircle(ForestDeep, radius = size.minDimension * 0.14f, center = c)
    }
}

@Composable
fun AdvisorMedallion(decreeId: String, modifier: Modifier = Modifier) {
    Canvas(modifier.size(64.dp)) {
        drawCircle(Lantern, radius = size.minDimension * 0.48f)
        drawCircle(Parchment, radius = size.minDimension * 0.40f)
        val role = advisorRole(decreeId)
        when (role) {
            "Bard" -> drawHorn(Clay)
            "Blacksmith" -> drawAnvil(Ink)
            "Marshal" -> drawSwordsIcon(Forest)
            "Envoy" -> drawScrollIcon(Forest)
            else -> drawKeepIcon(Forest)
        }
    }
}

fun advisorRole(decreeId: String): String = when (decreeId) {
    "bard_omen" -> "Bard"
    "forge_guild" -> "Blacksmith"
    "winter_wolves", "militia_call" -> "Marshal"
    "border_envoy" -> "Envoy"
    else -> "Steward"
}

private fun DrawScope.drawCoin(tint: Color) {
    drawCircle(Lantern, radius = size.minDimension * 0.42f)
    drawCircle(tint, radius = size.minDimension * 0.42f, style = Stroke(2f))
    drawCircle(Color(0xFFE8C96A), radius = size.minDimension * 0.18f)
}

private fun DrawScope.drawWheat(tint: Color) {
    val mid = size.width / 2f
    drawLine(tint, Offset(mid, size.height * 0.9f), Offset(mid, size.height * 0.2f), 2.4f, StrokeCap.Round)
    drawOval(tint, Offset(mid - 7f, size.height * 0.18f), Size(7f, 12f))
    drawOval(tint, Offset(mid, size.height * 0.28f), Size(7f, 12f))
    drawOval(tint, Offset(mid - 6f, size.height * 0.42f), Size(6f, 10f))
}

private fun DrawScope.drawLog(tint: Color) {
    drawRoundRect(
        tint,
        Offset(2f, size.height * 0.35f),
        Size(size.width - 4f, size.height * 0.32f),
        androidx.compose.ui.geometry.CornerRadius(6f, 6f)
    )
    drawCircle(ParchmentDark, radius = size.height * 0.16f, center = Offset(size.width * 0.22f, size.height * 0.51f))
}

private fun DrawScope.drawIngot(tint: Color) {
    val path =
        Path().apply {
            moveTo(size.width * 0.18f, size.height * 0.62f)
            lineTo(size.width * 0.32f, size.height * 0.32f)
            lineTo(size.width * 0.78f, size.height * 0.32f)
            lineTo(size.width * 0.88f, size.height * 0.62f)
            close()
        }
    drawPath(path, tint)
}

private fun DrawScope.drawVillager(tint: Color) {
    drawCircle(tint, radius = size.minDimension * 0.16f, center = Offset(size.width / 2f, size.height * 0.28f))
    drawRoundRect(
        tint,
        Offset(size.width * 0.28f, size.height * 0.46f),
        Size(size.width * 0.44f, size.height * 0.42f),
        androidx.compose.ui.geometry.CornerRadius(6f, 6f)
    )
}

private fun DrawScope.drawHeartBanner(tint: Color) {
    val path =
        Path().apply {
            moveTo(size.width * 0.5f, size.height * 0.82f)
            cubicTo(size.width * 0.1f, size.height * 0.52f, size.width * 0.18f, size.height * 0.18f, size.width * 0.5f, size.height * 0.38f)
            cubicTo(size.width * 0.82f, size.height * 0.18f, size.width * 0.9f, size.height * 0.52f, size.width * 0.5f, size.height * 0.82f)
        }
    drawPath(path, Clay)
    drawPath(path, tint, style = Stroke(1.6f))
}

private fun DrawScope.drawKeepIcon(tint: Color) {
    drawRect(tint, Offset(size.width * 0.22f, size.height * 0.38f), Size(size.width * 0.56f, size.height * 0.5f))
    drawRect(tint, Offset(size.width * 0.16f, size.height * 0.28f), Size(size.width * 0.16f, size.height * 0.18f))
    drawRect(tint, Offset(size.width * 0.68f, size.height * 0.28f), Size(size.width * 0.16f, size.height * 0.18f))
    drawRect(Parchment, Offset(size.width * 0.42f, size.height * 0.62f), Size(size.width * 0.16f, size.height * 0.26f))
}

private fun DrawScope.drawScrollIcon(tint: Color) {
    drawRoundRect(
        tint,
        Offset(size.width * 0.22f, size.height * 0.18f),
        Size(size.width * 0.56f, size.height * 0.64f),
        androidx.compose.ui.geometry.CornerRadius(4f, 4f)
    )
    drawLine(Parchment, Offset(size.width * 0.34f, size.height * 0.38f), Offset(size.width * 0.66f, size.height * 0.38f), 2f)
    drawLine(Parchment, Offset(size.width * 0.34f, size.height * 0.52f), Offset(size.width * 0.66f, size.height * 0.52f), 2f)
}

private fun DrawScope.drawCompassIcon(tint: Color) {
    drawCircle(tint, radius = size.minDimension * 0.38f, style = Stroke(2.4f))
    val path =
        Path().apply {
            moveTo(size.width * 0.5f, size.height * 0.18f)
            lineTo(size.width * 0.62f, size.height * 0.5f)
            lineTo(size.width * 0.5f, size.height * 0.82f)
            lineTo(size.width * 0.38f, size.height * 0.5f)
            close()
        }
    drawPath(path, tint)
}

private fun DrawScope.drawSwordsIcon(tint: Color) {
    drawLine(tint, Offset(size.width * 0.22f, size.height * 0.78f), Offset(size.width * 0.78f, size.height * 0.22f), 3f, StrokeCap.Round)
    drawLine(tint, Offset(size.width * 0.78f, size.height * 0.78f), Offset(size.width * 0.22f, size.height * 0.22f), 3f, StrokeCap.Round)
}

private fun DrawScope.drawBookIcon(tint: Color) {
    drawRoundRect(
        tint,
        Offset(size.width * 0.18f, size.height * 0.2f),
        Size(size.width * 0.64f, size.height * 0.6f),
        androidx.compose.ui.geometry.CornerRadius(3f, 3f)
    )
    drawLine(Parchment, Offset(size.width * 0.5f, size.height * 0.22f), Offset(size.width * 0.5f, size.height * 0.78f), 2f)
}

private fun DrawScope.drawShield(tint: Color) {
    val path =
        Path().apply {
            moveTo(size.width * 0.5f, size.height * 0.12f)
            lineTo(size.width * 0.82f, size.height * 0.28f)
            lineTo(size.width * 0.74f, size.height * 0.7f)
            lineTo(size.width * 0.5f, size.height * 0.9f)
            lineTo(size.width * 0.26f, size.height * 0.7f)
            lineTo(size.width * 0.18f, size.height * 0.28f)
            close()
        }
    drawPath(path, tint)
}

private fun DrawScope.drawBow(tint: Color) {
    drawArc(
        tint,
        250f,
        220f,
        false,
        Offset(size.width * 0.18f, size.height * 0.12f),
        Size(size.width * 0.5f, size.height * 0.76f),
        style = Stroke(2.6f)
    )
    drawLine(tint, Offset(size.width * 0.28f, size.height * 0.2f), Offset(size.width * 0.28f, size.height * 0.8f), 2f)
    drawLine(tint, Offset(size.width * 0.28f, size.height * 0.5f), Offset(size.width * 0.82f, size.height * 0.5f), 2.2f, StrokeCap.Round)
}

private fun DrawScope.drawLance(tint: Color) {
    drawLine(tint, Offset(size.width * 0.18f, size.height * 0.78f), Offset(size.width * 0.82f, size.height * 0.22f), 3f, StrokeCap.Round)
    drawCircle(tint, radius = 4f, center = Offset(size.width * 0.34f, size.height * 0.62f))
}

private fun DrawScope.drawHorn(tint: Color) {
    val path =
        Path().apply {
            moveTo(size.width * 0.18f, size.height * 0.42f)
            quadraticTo(size.width * 0.4f, size.height * 0.18f, size.width * 0.82f, size.height * 0.32f)
            quadraticTo(size.width * 0.7f, size.height * 0.7f, size.width * 0.28f, size.height * 0.7f)
            close()
        }
    drawPath(path, tint)
}

private fun DrawScope.drawAnvil(tint: Color) {
    drawRect(tint, Offset(size.width * 0.18f, size.height * 0.38f), Size(size.width * 0.64f, size.height * 0.18f))
    drawRect(tint, Offset(size.width * 0.38f, size.height * 0.56f), Size(size.width * 0.24f, size.height * 0.22f))
}

private fun DrawScope.drawAwning(tint: Color) {
    drawRect(tint, Offset(size.width * 0.12f, size.height * 0.22f), Size(size.width * 0.76f, size.height * 0.18f))
    drawRect(Clay, Offset(size.width * 0.22f, size.height * 0.42f), Size(size.width * 0.56f, size.height * 0.4f))
}

private fun DrawScope.drawGranaryIcon(tint: Color) {
    drawCircle(tint, radius = size.minDimension * 0.32f, center = Offset(size.width / 2f, size.height * 0.58f))
    drawRect(Clay, Offset(size.width * 0.38f, size.height * 0.22f), Size(size.width * 0.24f, size.height * 0.16f))
}
