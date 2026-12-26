package com.slavs109.littleblacksmith

import com.google.common.truth.Truth.assertThat
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.EconomyEngine
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.Season
import org.junit.Test

class EconomyTest {
    @Test
    fun quadraticUpgradeCostsGrowWithLevel() {
        val first = EconomyEngine.upgradeCost(BuildingId.FARMSTEAD, 1)
        val second = EconomyEngine.upgradeCost(BuildingId.FARMSTEAD, 2)
        val third = EconomyEngine.upgradeCost(BuildingId.FARMSTEAD, 3)
        assertThat(second.gold).isGreaterThan(first.gold)
        assertThat(third.gold).isGreaterThan(second.gold)
        assertThat(third.gold - second.gold).isGreaterThan(second.gold - first.gold)
        assertThat(first.gold).isEqualTo(12 * 4)
        assertThat(second.gold).isEqualTo(12 * 9)
    }

    @Test
    fun upgradeSpendsResourcesAndRaisesLevel() {
        val start = GameEngine.newGame(1_000L).copy(
            resources = GameEngine.newGame(1_000L).resources.copy(gold = 400, timber = 200, iron = 80, grain = 80)
        )
        val upgraded = GameEngine.upgradeBuilding(start, BuildingId.KEEP)
        assertThat(upgraded.buildingLevel(BuildingId.KEEP)).isEqualTo(2)
        assertThat(upgraded.resources.gold).isLessThan(start.resources.gold)
        assertThat(upgraded.resources.housing).isGreaterThan(start.resources.housing)
    }

    @Test
    fun unaffordableUpgradeIsRejected() {
        val start = GameEngine.newGame(1_000L).copy(
            resources = GameEngine.newGame(1_000L).resources.copy(gold = 0, timber = 0, iron = 0, grain = 0)
        )
        val next = GameEngine.upgradeBuilding(start, BuildingId.MARKET)
        assertThat(next.buildingLevel(BuildingId.MARKET)).isEqualTo(1)
        assertThat(next.resources.gold).isEqualTo(0)
    }

    @Test
    fun seasonalModifiersFavorTheirFantasy() {
        assertThat(EconomyEngine.seasonGrainMod(Season.SPRING)).isGreaterThan(EconomyEngine.seasonGrainMod(Season.SUMMER))
        assertThat(EconomyEngine.seasonTradeMod(Season.SUMMER)).isGreaterThan(EconomyEngine.seasonTradeMod(Season.WINTER))
        assertThat(EconomyEngine.seasonGrainMod(Season.AUTUMN)).isGreaterThan(EconomyEngine.seasonGrainMod(Season.SPRING))
        assertThat(EconomyEngine.seasonGrainMod(Season.WINTER)).isLessThan(1.0)
    }

    @Test
    fun winterAppliesGrainUpkeep() {
        val summer = GameEngine.newGame(1L).copy(season = Season.SUMMER)
        val winter = summer.copy(season = Season.WINTER)
        val summerTick = EconomyEngine.hourlyProduction(summer)
        val winterTick = EconomyEngine.hourlyProduction(winter)
        assertThat(winterTick.grain).isLessThan(summerTick.grain)
    }

    @Test
    fun offlineProductionCapsAtEightHours() {
        val start = GameEngine.newGame(0L)
        val eight = EconomyEngine.applyHours(start, 8.0).second
        val twenty = EconomyEngine.applyHours(start, 20.0).second
        assertThat(eight.hoursApplied).isEqualTo(8.0)
        assertThat(twenty.hoursApplied).isEqualTo(8.0)
        assertThat(twenty.gold).isEqualTo(eight.gold)
        assertThat(twenty.timber).isEqualTo(eight.timber)
    }

    @Test
    fun applyOfflineUsesElapsedTimeAndCap() {
        val start = GameEngine.newGame(0L).copy(lastSeenEpochMs = 0L)
        val afterTwo = GameEngine.applyOffline(start, 2L * 3_600_000L)
        val afterDay = GameEngine.applyOffline(start, 24L * 3_600_000L)
        val afterEight = GameEngine.applyOffline(start, 8L * 3_600_000L)
        assertThat(afterTwo.resources.gold).isGreaterThan(start.resources.gold)
        assertThat(afterDay.resources.gold).isEqualTo(afterEight.resources.gold)
    }

    @Test
    fun workerAssignmentsCannotExceedPopulation() {
        val start = GameEngine.newGame(1L)
        val next =
            GameEngine.setWorkers(
                start,
                start.workers.copy(farmers = 50, woodcutters = 50)
            )
        assertThat(next.workers.total).isAtMost(start.resources.population)
    }
}
