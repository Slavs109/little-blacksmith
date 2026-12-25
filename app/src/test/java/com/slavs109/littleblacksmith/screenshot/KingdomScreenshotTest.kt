package com.slavs109.littleblacksmith.screenshot

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.Season
import com.slavs109.littleblacksmith.ui.CrownfallTheme
import com.slavs109.littleblacksmith.ui.ForestDeep
import com.slavs109.littleblacksmith.ui.KingdomDiorama
import com.slavs109.littleblacksmith.ui.Parchment
import org.junit.Rule
import org.junit.Test

class KingdomScreenshotTest {
    @get:Rule
    val paparazzi =
        Paparazzi(
            deviceConfig = DeviceConfig.PIXEL_6,
            theme = "android:Theme.Material.Light.NoActionBar"
        )

    @Test
    fun springDiorama() {
        snapshotSeason("spring-diorama", Season.SPRING, upgraded = false)
    }

    @Test
    fun winterUpgradedDiorama() {
        snapshotSeason("winter-upgraded-diorama", Season.WINTER, upgraded = true)
    }

    private fun snapshotSeason(name: String, season: Season, upgraded: Boolean) {
        var state =
            GameEngine.newGame(1L).copy(
                season = season,
                settings = GameEngine.newGame(1L).settings.copy(reducedMotion = true)
            )
        if (upgraded) {
            state =
                state.copy(
                    buildings = BuildingId.entries.associateWith { 5 }
                )
        }
        paparazzi.snapshot(name = name) {
            CrownfallTheme {
                SeasonCard(state)
            }
        }
    }
}

@Composable
private fun SeasonCard(state: com.slavs109.littleblacksmith.game.GameState) {
    Column(
        Modifier
            .fillMaxSize()
            .background(ForestDeep)
            .padding(12.dp)
    ) {
        Text("CROWNFALL", color = Parchment)
        Text("${state.season.displayName} · Year ${state.year}", color = Parchment)
        KingdomDiorama(state)
    }
}
