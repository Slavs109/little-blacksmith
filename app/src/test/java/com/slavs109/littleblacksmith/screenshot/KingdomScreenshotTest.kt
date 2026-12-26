package com.slavs109.littleblacksmith.screenshot

import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.slavs109.littleblacksmith.game.Army
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.Season
import com.slavs109.littleblacksmith.ui.CrownfallActions
import com.slavs109.littleblacksmith.ui.CrownfallGameUi
import com.slavs109.littleblacksmith.ui.CrownfallTab
import com.slavs109.littleblacksmith.ui.CrownfallTheme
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
    fun kingdomFullScreen() {
        snapshot("kingdom-full", CrownfallTab.KINGDOM, kingdomState())
    }

    @Test
    fun mapFullScreen() {
        snapshot("map-full", CrownfallTab.MAP, kingdomState())
    }

    @Test
    fun battleFullScreen() {
        val started = GameEngine.startBattle(kingdomState().copy(army = Army(6, 4, 2)), "ironkeep")
        val fought = GameEngine.fightRound(started)
        snapshot("battle-full", CrownfallTab.MAP, fought)
    }

    @Test
    fun courtDecreeFullScreen() {
        val court = GameEngine.advanceSeason(kingdomState(), 2L)
        snapshot("court-full", CrownfallTab.COURT, court)
    }

    private fun kingdomState() = GameEngine.newGame(1L).copy(
        season = Season.AUTUMN,
        tutorialSeen = true,
        settings = GameEngine.newGame(1L).settings.copy(reducedMotion = true),
        buildings = BuildingId.entries.associateWith { 3 }
    )

    private fun snapshot(name: String, tab: CrownfallTab, state: com.slavs109.littleblacksmith.game.GameState) {
        paparazzi.snapshot(name = name) {
            CrownfallTheme {
                CrownfallGameUi(
                    state = state,
                    tab = tab,
                    showSettings = false,
                    actions = CrownfallActions(),
                    selectedTerritoryId = "millford"
                )
            }
        }
    }
}
