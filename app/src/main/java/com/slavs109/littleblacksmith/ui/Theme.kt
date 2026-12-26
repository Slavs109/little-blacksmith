package com.slavs109.littleblacksmith.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.slavs109.littleblacksmith.R

val Forest = Color(0xFF1B1714)
val ForestDeep = Color(0xFF12100E)
val Parchment = Color(0xFFE8DAC0)
val ParchmentDark = Color(0xFFD4C4A4)
val Ink = Color(0xFF2A2118)
val Lantern = Color(0xFFC99A3B)
val Slate = Color(0xFF5C564E)
val Clay = Color(0xFF8B1E1E)
val Oxblood = Color(0xFFB52323)
val Moss = Color(0xFF3E4A38)
val Snow = Color(0xFFE8EEF2)
val Cream = Color(0xFFF3E6C8)
val Gunmetal = Color(0xFF2A2420)

val Cinzel = FontFamily(Font(R.font.cinzel, FontWeight.Normal), Font(R.font.cinzel, FontWeight.Bold))
val SourceSerif = FontFamily(Font(R.font.source_serif, FontWeight.Normal))

private val Colors =
    darkColorScheme(
        primary = Clay,
        onPrimary = Cream,
        secondary = Lantern,
        onSecondary = ForestDeep,
        background = ForestDeep,
        onBackground = Cream,
        surface = Parchment,
        onSurface = Ink,
        error = Oxblood
    )

private val Type =
    Typography(
        displayLarge = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 30.sp, color = Lantern),
        headlineMedium = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 22.sp, color = Ink),
        titleMedium = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = Ink),
        bodyLarge = TextStyle(fontFamily = SourceSerif, fontSize = 16.sp, color = Ink, lineHeight = 22.sp),
        bodyMedium = TextStyle(fontFamily = SourceSerif, fontSize = 14.sp, color = Ink, lineHeight = 20.sp),
        labelLarge = TextStyle(fontFamily = Cinzel, fontWeight = FontWeight.Bold, fontSize = 13.sp, color = Cream)
    )

@Composable
fun CrownfallTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = Colors, typography = Type, content = content)
}

fun crownAuthority(morale: Int, diplomacy: Int): Int = ((morale + diplomacy) / 2).coerceIn(0, 100)

fun dreadFrom(authority: Int): Int = (100 - authority).coerceIn(0, 100)
