package com.slavs109.littleblacksmith.ui

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.Terrain
import com.slavs109.littleblacksmith.game.Territory
import kotlin.math.hypot

private data class MapNode(val id: String, val x: Float, val y: Float)

private val nodes =
    listOf(
        MapNode("home", 0.42f, 0.78f),
        MapNode("millford", 0.28f, 0.62f),
        MapNode("oakwatch", 0.16f, 0.38f),
        MapNode("cairn", 0.46f, 0.30f),
        MapNode("reedmere", 0.64f, 0.68f),
        MapNode("thornwood", 0.36f, 0.50f),
        MapNode("highcairn", 0.74f, 0.42f),
        MapNode("ironkeep", 0.84f, 0.22f)
    )

@Composable
fun RealmMap(state: GameState, selectedId: String?, onSelect: (String) -> Unit, modifier: Modifier = Modifier) {
    Canvas(
        modifier =
        modifier
            .fillMaxWidth()
            .height(292.dp)
            .pointerInput(state.territories, selectedId) {
                detectTapGestures { tap ->
                    val hit =
                        nodes.firstOrNull { node ->
                            node.id != "home" &&
                                hypot(tap.x - node.x * size.width, tap.y - node.y * size.height) < 32f
                        }
                    if (hit != null) onSelect(hit.id)
                }
            }
    ) {
        val s = size.width / 360f
        drawParchment(s)
        drawInkLandscape(s)
        drawTerritoryWashes(state, s)
        drawRoads(s)
        drawCompass(s)
        drawMarker(nodes.first { it.id == "home" }, conquered = true, selected = false, home = true, s = s)
        state.territories.forEach { land ->
            val node = nodes.first { it.id == land.id }
            drawMarker(node, land.conquered, land.id == selectedId, home = false, land = land, s = s)
            drawLabel(land.name, node, s, labelAbove(land.id))
        }
        drawLabel("Crownfall", nodes.first { it.id == "home" }, s, above = false)
    }
}

private fun DrawScope.drawParchment(s: Float) {
    drawRect(Color(0xFFC4A878))
    for (i in 0..40) {
        val x = ((i * 73) % size.width.toInt().coerceAtLeast(1)).toFloat()
        val y = ((i * 47) % size.height.toInt().coerceAtLeast(1)).toFloat()
        drawCircle(Color(0x228A6A32), radius = 1.4f * s, center = Offset(x, y))
    }
    drawRect(Color(0xFF2A1C12), style = Stroke(width = 10f * s))
    drawRect(Color(0xFF8A6A32), Offset(8f * s, 8f * s), Size(size.width - 16f * s, size.height - 16f * s), style = Stroke(2.2f * s))
    drawCorner(Offset(14f * s, 14f * s), s)
    drawCorner(Offset(size.width - 14f * s, 14f * s), s)
    drawCorner(Offset(14f * s, size.height - 14f * s), s)
    drawCorner(Offset(size.width - 14f * s, size.height - 14f * s), s)
}

private fun DrawScope.drawCorner(at: Offset, s: Float) {
    drawLine(Color(0xFF5A3A18), Offset(at.x - 8f * s, at.y), Offset(at.x + 8f * s, at.y), 2f * s)
    drawLine(Color(0xFF5A3A18), Offset(at.x, at.y - 8f * s), Offset(at.x, at.y + 8f * s), 2f * s)
}

private fun DrawScope.drawInkLandscape(s: Float) {
    val coast =
        Path().apply {
            moveTo(size.width * 0.08f, size.height * 0.18f)
            quadraticTo(size.width * 0.2f, size.height * 0.08f, size.width * 0.4f, size.height * 0.16f)
            quadraticTo(size.width * 0.7f, size.height * 0.06f, size.width * 0.92f, size.height * 0.2f)
            quadraticTo(size.width * 0.96f, size.height * 0.55f, size.width * 0.88f, size.height * 0.86f)
            quadraticTo(size.width * 0.5f, size.height * 0.96f, size.width * 0.12f, size.height * 0.84f)
            quadraticTo(size.width * 0.04f, size.height * 0.5f, size.width * 0.08f, size.height * 0.18f)
            close()
        }
    drawPath(coast, Color(0xFFB08958))
    drawPath(coast, Color(0xFF3A2818), style = Stroke(2.6f * s))
    val river =
        Path().apply {
            moveTo(size.width * 0.18f, size.height * 0.22f)
            quadraticTo(size.width * 0.34f, size.height * 0.4f, size.width * 0.3f, size.height * 0.62f)
            quadraticTo(size.width * 0.4f, size.height * 0.78f, size.width * 0.58f, size.height * 0.74f)
        }
    drawPath(river, Color(0xFF3A4A52), style = Stroke(6f * s))
    drawForestMark(Offset(size.width * 0.18f, size.height * 0.42f), s)
    drawForestMark(Offset(size.width * 0.34f, size.height * 0.52f), s)
    drawForestMark(Offset(size.width * 0.22f, size.height * 0.50f), s * 0.8f)
    drawMountainMark(Offset(size.width * 0.48f, size.height * 0.28f), s)
    drawMountainMark(Offset(size.width * 0.74f, size.height * 0.40f), s)
    drawMountainMark(Offset(size.width * 0.80f, size.height * 0.34f), s * 0.75f)
}

private fun DrawScope.drawTerritoryWashes(state: GameState, s: Float) {
    state.territories.forEach { land ->
        val node = nodes.first { it.id == land.id }
        val c = Offset(node.x * size.width, node.y * size.height)
        val wash = if (land.conquered) Color(0x55C99A3B) else Color(0x668B1E1E)
        drawCircle(wash, radius = 28f * s, center = c)
    }
}

private fun DrawScope.drawForestMark(at: Offset, s: Float) {
    drawPath(
        Path().apply {
            moveTo(at.x, at.y - 14f * s)
            lineTo(at.x + 9f * s, at.y + 7f * s)
            lineTo(at.x - 9f * s, at.y + 7f * s)
            close()
        },
        Color(0xFF2A3A28)
    )
}

private fun DrawScope.drawMountainMark(at: Offset, s: Float) {
    drawPath(
        Path().apply {
            moveTo(at.x, at.y - 16f * s)
            lineTo(at.x + 14f * s, at.y + 9f * s)
            lineTo(at.x - 14f * s, at.y + 9f * s)
            close()
        },
        Color(0xFF4A3A28)
    )
    drawPath(
        Path().apply {
            moveTo(at.x, at.y - 16f * s)
            lineTo(at.x + 5f * s, at.y - 6f * s)
            lineTo(at.x - 4f * s, at.y - 5f * s)
            close()
        },
        Color(0xFFD8C8A8)
    )
}

private fun DrawScope.drawRoads(s: Float) {
    val home = nodes.first { it.id == "home" }
    nodes.filter { it.id != "home" }.forEach { node ->
        drawLine(
            Color(0xAA3A2818),
            Offset(home.x * size.width, home.y * size.height),
            Offset(node.x * size.width, node.y * size.height),
            strokeWidth = 2.2f * s
        )
    }
}

private fun DrawScope.drawCompass(s: Float) {
    val c = Offset(size.width * 0.12f, size.height * 0.82f)
    drawCircle(Color(0xFF3A2818), radius = 16f * s, center = c, style = Stroke(2f * s))
    drawPath(
        Path().apply {
            moveTo(c.x, c.y - 14f * s)
            lineTo(c.x + 5f * s, c.y)
            lineTo(c.x, c.y + 14f * s)
            lineTo(c.x - 5f * s, c.y)
            close()
        },
        Oxblood
    )
}

private fun DrawScope.drawMarker(node: MapNode, conquered: Boolean, selected: Boolean, home: Boolean, s: Float, land: Territory? = null) {
    val c = Offset(node.x * size.width, node.y * size.height)
    val fill =
        when {
            home -> Lantern
            conquered -> Color(0xFFC99A3B)
            else -> Oxblood
        }
    drawCircle(if (selected) Cream else Color(0xFF2A1C12), radius = if (selected) 16f * s else 13f * s, center = c)
    drawCircle(fill, radius = 10f * s, center = c)
    if (home || land?.terrain == Terrain.FORTRESS || conquered) {
        drawRect(ForestDeep, Offset(c.x - 4.5f * s, c.y - 3.5f * s), Size(9f * s, 8f * s))
        drawRect(ForestDeep, Offset(c.x - 6f * s, c.y - 6f * s), Size(3f * s, 3f * s))
        drawRect(ForestDeep, Offset(c.x + 3f * s, c.y - 6f * s), Size(3f * s, 3f * s))
    } else {
        drawCircle(Cream, radius = 3.2f * s, center = c)
    }
}

private fun labelAbove(id: String): Boolean = id == "oakwatch" || id == "thornwood" || id == "cairn"

private fun labelShiftX(id: String): Float = when (id) {
    "millford" -> -0.04f
    "thornwood" -> 0.06f
    "ironkeep" -> 0.02f
    "oakwatch" -> -0.02f
    else -> 0f
}

private fun DrawScope.drawLabel(text: String, node: MapNode, s: Float, above: Boolean) {
    val paint =
        Paint().apply {
            color = android.graphics.Color.parseColor("#2A1C12")
            textSize = 10.5f * s
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
            isAntiAlias = true
            textAlign = Paint.Align.CENTER
        }
    val id = nodes.first { it.x == node.x && it.y == node.y }.id
    drawContext.canvas.nativeCanvas.drawText(
        text.uppercase(),
        (node.x + labelShiftX(id)) * size.width,
        node.y * size.height + if (above) -18f * s else 24f * s,
        paint
    )
}
