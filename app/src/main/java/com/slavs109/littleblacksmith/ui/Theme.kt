package com.slavs109.littleblacksmith.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.slavs109.littleblacksmith.R

val Forest = Color(0xFF1B3A2A)
val ForestDeep = Color(0xFF12261C)
val Parchment = Color(0xFFF3E6C8)
val ParchmentDark = Color(0xFFE2D0A8)
val Ink = Color(0xFF2A2118)
val Lantern = Color(0xFFC9A227)
val Slate = Color(0xFF5C6B73)
val Clay = Color(0xFF8C4A32)
val Moss = Color(0xFF3E6B4F)
val Snow = Color(0xFFE8EEF2)

val Cinzel = FontFamily(Font(R.font.cinzel, FontWeight.Normal), Font(R.font.cinzel, FontWeight.Bold))
val SourceSerif = FontFamily(Font(R.font.source_serif, FontWeight.Normal))

private val Colors =
    lightColorScheme(
        primary = Forest,
        onPrimary = Parchment,
        secondary = Lantern,
        onSecondary = Ink,
        background = ForestDeep,
        onBackground = Parchment,
        surface = Parchment,
        onSurface = Ink,
        error = Clay
    )

private val Type =
    Typography(
        displayLarge = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 34.sp, color = Lantern),
        headlineMedium = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 22.sp, color = Forest),
        titleMedium = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = Forest),
        bodyLarge = TextStyle(fontFamily = SourceSerif, fontSize = 16.sp, color = Ink, lineHeight = 22.sp),
        bodyMedium = TextStyle(fontFamily = SourceSerif, fontSize = 14.sp, color = Ink, lineHeight = 20.sp),
        labelLarge = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 13.sp)
    )

@Composable
fun CrownfallTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = Colors, typography = Type, content = content)
}
