package com.slavs109.littleblacksmith.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.game.BattleState
import com.slavs109.littleblacksmith.game.Stance
import com.slavs109.littleblacksmith.game.Terrain
import com.slavs109.littleblacksmith.game.UnitType

@Composable
fun BattleCanvas(battle: BattleState, terrain: Terrain, modifier: Modifier = Modifier) {
    Canvas(
        modifier =
        modifier
            .fillMaxWidth()
            .height(196.dp)
    ) {
        val s = size.width / 360f
        drawBattlefield(terrain, s)
        drawArmy(battle.player.infantry, battle.player.archers, battle.player.cavalry, left = true, s)
        drawArmy(battle.enemy.infantry, battle.enemy.archers, battle.enemy.cavalry, left = false, s)
        drawBanner(Offset(size.width * 0.08f, size.height * 0.26f), Lantern, Oxblood, s)
        drawBanner(Offset(size.width * 0.88f, size.height * 0.26f), Oxblood, Lantern, s)
        drawBattleFx(battle.playerStance, battle.round, s)
        drawStrength(battle, s)
        drawRect(
            Brush.radialGradient(
                colors = listOf(Color.Transparent, Color(0xBB0A0806)),
                center = Offset(size.width / 2f, size.height / 2f),
                radius = size.maxDimension * 0.72f
            )
        )
        drawRect(Lantern.copy(alpha = 0.5f), style = Stroke(width = 2.5f * s))
    }
}

private fun DrawScope.drawBattlefield(terrain: Terrain, s: Float) {
    val skyTop =
        when (terrain) {
            Terrain.PLAINS -> Color(0xFF2A1812)
            Terrain.FOREST -> Color(0xFF141814)
            Terrain.HILLS -> Color(0xFF221810)
            Terrain.FORTRESS -> Color(0xFF121418)
        }
    val skyHorizon =
        when (terrain) {
            Terrain.PLAINS -> Color(0xFFC46A32)
            Terrain.FOREST -> Color(0xFF3A2A22)
            Terrain.HILLS -> Color(0xFF8A4A28)
            Terrain.FORTRESS -> Color(0xFF3A3030)
        }
    val ground =
        when (terrain) {
            Terrain.PLAINS -> Color(0xFF2E2A22)
            Terrain.FOREST -> Color(0xFF1A2218)
            Terrain.HILLS -> Color(0xFF2C261C)
            Terrain.FORTRESS -> Color(0xFF242628)
        }
    drawRect(Brush.verticalGradient(listOf(skyTop, skyHorizon, Color(0xFF1A1410))))
    drawCircle(Color(0x66E0A04A), radius = 36f * s, center = Offset(size.width * 0.72f, size.height * 0.16f))
    drawPath(
        Path().apply {
            moveTo(0f, size.height * 0.40f)
            lineTo(size.width * 0.18f, size.height * 0.28f)
            lineTo(size.width * 0.34f, size.height * 0.38f)
            lineTo(size.width * 0.52f, size.height * 0.24f)
            lineTo(size.width * 0.70f, size.height * 0.36f)
            lineTo(size.width * 0.88f, size.height * 0.26f)
            lineTo(size.width, size.height * 0.34f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        },
        Color(0xFF1A1410)
    )
    drawRect(ground, topLeft = Offset(0f, size.height * 0.46f), size = Size(size.width, size.height * 0.54f))
    drawTerrainDetail(terrain, s)
}

private fun DrawScope.drawTerrainDetail(terrain: Terrain, s: Float) {
    when (terrain) {
        Terrain.PLAINS -> {
            drawOval(Color(0xFF3A3428), Offset(size.width * 0.22f, size.height * 0.68f), Size(70f * s, 22f * s))
            drawOval(Color(0xFF3A3428), Offset(size.width * 0.62f, size.height * 0.76f), Size(58f * s, 18f * s))
        }
        Terrain.FOREST -> {
            drawBurnedTree(size.width * 0.08f, size.height * 0.52f, s)
            drawBurnedTree(size.width * 0.92f, size.height * 0.50f, s)
            drawBurnedTree(size.width * 0.18f, size.height * 0.60f, s * 0.8f)
        }
        Terrain.HILLS -> drawHillRidge()
        Terrain.FORTRESS -> drawFortressSilhouette(s)
    }
}

private fun DrawScope.drawHillRidge() {
    drawPath(
        Path().apply {
            moveTo(0f, size.height * 0.62f)
            quadraticTo(size.width * 0.3f, size.height * 0.42f, size.width * 0.55f, size.height * 0.60f)
            quadraticTo(size.width * 0.8f, size.height * 0.78f, size.width, size.height * 0.55f)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        },
        Color(0xFF3A3024)
    )
}

private fun DrawScope.drawFortressSilhouette(s: Float) {
    drawRect(Color(0xFF2A2C30), Offset(size.width * 0.70f, size.height * 0.26f), Size(size.width * 0.28f, size.height * 0.40f))
    for (i in 0..5) {
        drawRect(Color(0xFF2A2C30), Offset(size.width * 0.70f + i * 16f * s, size.height * 0.22f), Size(10f * s, 12f * s))
    }
    drawRect(Color(0xFF1A1410), Offset(size.width * 0.80f, size.height * 0.50f), Size(18f * s, 30f * s))
    drawRect(Color(0xFFE0A04A), Offset(size.width * 0.74f, size.height * 0.34f), Size(8f * s, 10f * s))
}

private fun DrawScope.drawBurnedTree(x: Float, y: Float, s: Float) {
    drawLine(Color(0xFF2A1C14), Offset(x, y), Offset(x, y - 36f * s), 3.2f * s, StrokeCap.Round)
    drawLine(Color(0xFF2A1C14), Offset(x, y - 22f * s), Offset(x + 12f * s, y - 32f * s), 2.2f * s, StrokeCap.Round)
    drawLine(Color(0xFF2A1C14), Offset(x, y - 18f * s), Offset(x - 10f * s, y - 28f * s), 2.2f * s, StrokeCap.Round)
}

private fun DrawScope.drawArmy(infantry: Int, archers: Int, cavalry: Int, left: Boolean, s: Float) {
    val baseX = if (left) size.width * 0.14f else size.width * 0.58f
    val facing = if (left) 1f else -1f
    fun place(count: Int, y: Float, type: UnitType) {
        repeat(count.coerceAtMost(6)) { i ->
            val x = baseX + i * 26f * s * facing
            when (type) {
                UnitType.INFANTRY -> drawInfantry(Offset(x, y), left, s)
                UnitType.ARCHERS -> drawArcher(Offset(x, y), left, s)
                UnitType.CAVALRY -> drawCavalry(Offset(x, y), left, s)
            }
        }
    }
    place(archers, size.height * 0.50f, UnitType.ARCHERS)
    place(infantry, size.height * 0.66f, UnitType.INFANTRY)
    place(cavalry, size.height * 0.82f, UnitType.CAVALRY)
}

private fun DrawScope.drawInfantry(at: Offset, left: Boolean, s: Float) {
    val body = if (left) Color(0xFF3A342C) else Color(0xFF4A2220)
    val shield = if (left) Lantern else Oxblood
    drawCircle(Color(0xFFC4A888), radius = 5.2f * s, center = Offset(at.x, at.y - 16f * s))
    drawRect(Color(0xFF2A2420), Offset(at.x - 6f * s, at.y - 20f * s), Size(12f * s, 5f * s))
    drawRoundRect(body, Offset(at.x - 7f * s, at.y - 12f * s), Size(14f * s, 20f * s), CornerRadius(2f, 2f))
    drawRoundRect(
        shield,
        Offset(at.x + if (left) -16f * s else 8f * s, at.y - 10f * s),
        Size(10f * s, 16f * s),
        CornerRadius(2f, 2f)
    )
    drawLine(
        Color(0xFFD8D0C0),
        Offset(at.x + if (left) 4f * s else -4f * s, at.y - 8f * s),
        Offset(at.x + if (left) 12f * s else -12f * s, at.y - 28f * s),
        2.2f * s,
        StrokeCap.Round
    )
}

private fun DrawScope.drawArcher(at: Offset, left: Boolean, s: Float) {
    val cloak = if (left) Color(0xFF2E3A2C) else Color(0xFF4A2824)
    drawCircle(Color(0xFFC4A888), radius = 4.6f * s, center = Offset(at.x, at.y - 16f * s))
    drawPath(
        Path().apply {
            moveTo(at.x - 7f * s, at.y - 12f * s)
            lineTo(at.x + 7f * s, at.y - 12f * s)
            lineTo(at.x + 6f * s, at.y + 12f * s)
            lineTo(at.x - 6f * s, at.y + 12f * s)
            close()
        },
        cloak
    )
    drawArc(
        Color(0xFF6A4A28),
        if (left) 250f else 70f,
        200f,
        false,
        Offset(at.x - 10f * s, at.y - 18f * s),
        Size(16f * s, 26f * s),
        style = Stroke(2.4f * s)
    )
    drawLine(
        Cream,
        Offset(at.x + if (left) 2f * s else -2f * s, at.y - 6f * s),
        Offset(at.x + if (left) 16f * s else -16f * s, at.y - 6f * s),
        1.6f * s
    )
}

private fun DrawScope.drawCavalry(at: Offset, left: Boolean, s: Float) {
    val horse = if (left) Color(0xFF4A3424) else Color(0xFF3A241C)
    val dir = if (left) 1f else -1f
    drawRoundRect(horse, Offset(at.x - 14f * s, at.y - 2f * s), Size(28f * s, 12f * s), CornerRadius(5f, 5f))
    drawCircle(horse, radius = 6.5f * s, center = Offset(at.x + 14f * s * dir, at.y))
    drawLine(horse, Offset(at.x - 8f * s, at.y + 8f * s), Offset(at.x - 10f * s, at.y + 16f * s), 2.4f * s)
    drawLine(horse, Offset(at.x + 8f * s, at.y + 8f * s), Offset(at.x + 10f * s, at.y + 16f * s), 2.4f * s)
    drawCircle(Color(0xFFC4A888), radius = 4f * s, center = Offset(at.x, at.y - 12f * s))
    drawRect(if (left) Color(0xFF3A342C) else Color(0xFF4A2220), Offset(at.x - 5f * s, at.y - 10f * s), Size(10f * s, 10f * s))
    drawLine(
        Lantern,
        Offset(at.x, at.y - 8f * s),
        Offset(at.x + 20f * s * dir, at.y - 22f * s),
        2.2f * s,
        StrokeCap.Round
    )
}

private fun DrawScope.drawBanner(at: Offset, cloth: Color, trim: Color, s: Float) {
    drawLine(trim, at, Offset(at.x, at.y + 46f * s), 2.8f * s)
    drawPath(
        Path().apply {
            moveTo(at.x + 2f * s, at.y)
            lineTo(at.x + 28f * s, at.y + 10f * s)
            lineTo(at.x + 2f * s, at.y + 20f * s)
            close()
        },
        cloth
    )
}

private fun DrawScope.drawBattleFx(stance: Stance, round: Int, s: Float) {
    for (i in 0..3) {
        drawCircle(Color(0x33C8C0B4), radius = (8f + i * 3f) * s, center = Offset(size.width * (0.42f + i * 0.05f), size.height * 0.58f))
    }
    when (stance) {
        Stance.ARCHER_VOLLEY -> {
            for (i in 0..6) {
                val x = size.width * (0.26f + i * 0.07f)
                drawLine(Color(0xCCF3E6C8), Offset(x, size.height * 0.38f), Offset(x + 32f * s, size.height * 0.56f), 1.8f * s)
            }
        }
        Stance.FLANKING_CHARGE -> {
            drawCircle(Color(0x66C2A36B), radius = 18f * s, center = Offset(size.width * 0.48f, size.height * 0.80f))
            drawCircle(Color(0x44C2A36B), radius = 12f * s, center = Offset(size.width * 0.56f, size.height * 0.76f))
        }
        Stance.SHIELD_WALL, Stance.RALLY -> {
            if (round >= 1) {
                drawCircle(Color(0x66FFE08A), radius = 8f * s, center = Offset(size.width * 0.50f, size.height * 0.64f))
                drawLine(Lantern, Offset(size.width * 0.47f, size.height * 0.62f), Offset(size.width * 0.53f, size.height * 0.66f), 2f * s)
                drawLine(Oxblood, Offset(size.width * 0.53f, size.height * 0.62f), Offset(size.width * 0.47f, size.height * 0.66f), 2f * s)
            }
        }
    }
}

private fun DrawScope.drawStrength(battle: BattleState, s: Float) {
    val player = (battle.player.total / 18f).coerceIn(0.08f, 1f)
    val enemy = (battle.enemy.total / 18f).coerceIn(0.08f, 1f)
    val barW = size.width * 0.34f
    drawRoundRect(Color(0xFF1A1410), Offset(14f * s, 12f * s), Size(barW, 10f * s), CornerRadius(4f, 4f))
    drawRoundRect(Lantern, Offset(14f * s, 12f * s), Size(barW * player, 10f * s), CornerRadius(4f, 4f))
    drawRoundRect(Color(0xFF1A1410), Offset(size.width - 14f * s - barW, 12f * s), Size(barW, 10f * s), CornerRadius(4f, 4f))
    drawRoundRect(Oxblood, Offset(size.width - 14f * s - barW, 12f * s), Size(barW * enemy, 10f * s), CornerRadius(4f, 4f))
}
