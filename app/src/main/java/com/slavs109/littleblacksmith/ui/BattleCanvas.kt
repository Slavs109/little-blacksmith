package com.slavs109.littleblacksmith.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.game.BattleState
import com.slavs109.littleblacksmith.game.Terrain
import com.slavs109.littleblacksmith.game.UnitType

@Composable
fun BattleCanvas(battle: BattleState, terrain: Terrain, modifier: Modifier = Modifier) {
    Canvas(
        modifier =
        modifier
            .fillMaxWidth()
            .height(160.dp)
    ) {
        val ground =
            when (terrain) {
                Terrain.PLAINS -> Color(0xFF6B8F4E)
                Terrain.FOREST -> Color(0xFF2F5A38)
                Terrain.HILLS -> Color(0xFF7A6A4A)
                Terrain.FORTRESS -> Color(0xFF5C6B73)
            }
        drawRect(Color(0xFF87A8C4))
        drawRect(ground, topLeft = Offset(0f, size.height * 0.45f), size = Size(size.width, size.height * 0.55f))
        drawArmy(battle.player.infantry, battle.player.archers, battle.player.cavalry, left = true)
        drawArmy(battle.enemy.infantry, battle.enemy.archers, battle.enemy.cavalry, left = false)
        val playerRatio = battle.player.total / 24f
        val enemyRatio = battle.enemy.total / 24f
        drawRect(Forest, Offset(16f, 12f), Size(size.width * 0.38f * playerRatio.coerceIn(0.05f, 1f), 10f))
        drawRect(Clay, Offset(size.width * 0.52f, 12f), Size(size.width * 0.38f * enemyRatio.coerceIn(0.05f, 1f), 10f))
    }
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawArmy(infantry: Int, archers: Int, cavalry: Int, left: Boolean) {
    val baseX = if (left) size.width * 0.12f else size.width * 0.72f
    val color = if (left) Forest else Clay
    fun row(count: Int, y: Float, type: UnitType) {
        repeat(count.coerceAtMost(8)) { i ->
            val x = baseX + i * 12f
            when (type) {
                UnitType.INFANTRY -> drawRect(color, Offset(x, y), Size(8f, 16f))
                UnitType.ARCHERS -> drawCircle(color, 5f, Offset(x + 4f, y + 8f))
                UnitType.CAVALRY -> drawRect(Lantern, Offset(x, y + 4f), Size(12f, 10f))
            }
        }
    }
    row(infantry, size.height * 0.62f, UnitType.INFANTRY)
    row(archers, size.height * 0.52f, UnitType.ARCHERS)
    row(cavalry, size.height * 0.74f, UnitType.CAVALRY)
}
