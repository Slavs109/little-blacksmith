package com.slavs109.littleblacksmith.game

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

object EconomyEngine {
    fun upgradeCost(id: BuildingId, currentLevel: Int): UpgradeCost {
        val next = (currentLevel + 1).coerceAtLeast(1)
        val quad = next * next
        val ironHeavy = id == BuildingId.FORGE || id == BuildingId.BARRACKS || id == BuildingId.KEEP
        return UpgradeCost(
            gold = 12 * quad + if (id == BuildingId.KEEP) 8 else 0,
            timber = 5 * quad,
            iron = if (ironHeavy) 2 * quad else quad,
            grain = if (id == BuildingId.FARMSTEAD || id == BuildingId.GRANARY) quad else 0
        )
    }

    fun forgeCost(currentTier: Int, armor: Boolean): UpgradeCost {
        val next = (currentTier + 1).coerceAtLeast(1)
        val quad = next * next
        return UpgradeCost(
            gold = 18 * quad,
            timber = if (armor) 4 * quad else 2 * quad,
            iron = 6 * quad
        )
    }

    fun housingFor(keepLevel: Int): Int = 8 + keepLevel * 6

    fun armyCap(barracksLevel: Int, soldiers: Int): Int = 6 + barracksLevel * 4 + soldiers

    fun canAfford(resources: Resources, cost: UpgradeCost): Boolean = resources.gold >= cost.gold &&
        resources.timber >= cost.timber &&
        resources.iron >= cost.iron &&
        resources.grain >= cost.grain

    fun spend(resources: Resources, cost: UpgradeCost): Resources = resources
        .copy(
            gold = resources.gold - cost.gold,
            timber = resources.timber - cost.timber,
            iron = resources.iron - cost.iron,
            grain = resources.grain - cost.grain
        ).clamp()

    fun seasonGrainMod(season: Season): Double = when (season) {
        Season.SPRING -> 1.25
        Season.SUMMER -> 1.0
        Season.AUTUMN -> 1.50
        Season.WINTER -> 0.55
    }

    fun seasonTradeMod(season: Season): Double = when (season) {
        Season.SPRING -> 1.0
        Season.SUMMER -> 1.30
        Season.AUTUMN -> 1.10
        Season.WINTER -> 0.80
    }

    fun seasonTimberMod(season: Season): Double = when (season) {
        Season.SPRING -> 1.10
        Season.SUMMER -> 1.0
        Season.AUTUMN -> 1.05
        Season.WINTER -> 0.75
    }

    fun hourlyProduction(state: GameState): ProductionTick {
        val farm = state.buildingLevel(BuildingId.FARMSTEAD)
        val mill = state.buildingLevel(BuildingId.LUMBER_MILL)
        val forge = state.buildingLevel(BuildingId.FORGE)
        val market = state.buildingLevel(BuildingId.MARKET)
        val keep = state.buildingLevel(BuildingId.KEEP)
        val granary = state.buildingLevel(BuildingId.GRANARY)
        val workers = state.workers
        val moraleFactor = 0.55 + state.resources.morale / 200.0

        val grainGain =
            (
                farm * 1.6 * max(1, workers.farmers) * seasonGrainMod(state.season) * moraleFactor
                ).roundToInt()
        val timberGain =
            (
                mill * 1.3 * max(1, workers.woodcutters) * seasonTimberMod(state.season) * moraleFactor
                ).roundToInt()
        val ironGain =
            (
                forge * 0.7 * max(1, workers.miners) * moraleFactor
                ).roundToInt()
        val trade =
            (
                market * 1.1 * max(1, workers.merchants) * seasonTradeMod(state.season) * moraleFactor
                ).roundToInt()
        val tax = keep + state.conqueredCount() * 2
        val winterUpkeep =
            if (state.season == Season.WINTER) {
                max(1, state.resources.population - granary)
            } else {
                max(0, state.resources.population / 6)
            }
        val grainNet = grainGain - winterUpkeep
        val moraleDelta =
            when {
                grainNet < 0 -> -2
                state.resources.morale < 40 -> 1
                else -> 0
            }
        return ProductionTick(
            gold = trade + tax,
            grain = grainNet,
            timber = timberGain,
            iron = ironGain,
            moraleDelta = moraleDelta,
            hoursApplied = 1.0
        )
    }

    fun applyHours(state: GameState, hours: Double): Pair<GameState, ProductionTick> {
        val capped = hours.coerceIn(0.0, OFFLINE_CAP_HOURS)
        if (capped <= 0.0) {
            return state to ProductionTick(0, 0, 0, 0, 0, 0.0)
        }
        val hourly = hourlyProduction(state)
        val scale = capped
        val gold = (hourly.gold * scale).roundToInt()
        val grain = (hourly.grain * scale).roundToInt()
        val timber = (hourly.timber * scale).roundToInt()
        val iron = (hourly.iron * scale).roundToInt()
        val moraleDelta = (hourly.moraleDelta * scale).roundToInt()
        val housing = housingFor(state.buildingLevel(BuildingId.KEEP))
        var population = state.resources.population
        if (population < housing && state.resources.grain + grain > population && state.resources.morale >= 45) {
            val growth = min(housing - population, max(0, (capped / 3.0).toInt()))
            population += growth
        }
        val nextResources =
            state.resources
                .copy(
                    gold = state.resources.gold + gold,
                    grain = state.resources.grain + grain,
                    timber = state.resources.timber + timber,
                    iron = state.resources.iron + iron,
                    morale = state.resources.morale + moraleDelta,
                    housing = housing,
                    population = population.coerceAtMost(housing)
                ).clamp()
        val tick =
            ProductionTick(
                gold = gold,
                grain = grain,
                timber = timber,
                iron = iron,
                moraleDelta = moraleDelta,
                hoursApplied = capped
            )
        return state.copy(resources = nextResources) to tick
    }

    fun applyOffline(state: GameState, nowMs: Long): Pair<GameState, ProductionTick> {
        if (state.lastSeenEpochMs < 0L || nowMs <= state.lastSeenEpochMs) {
            return state.copy(lastSeenEpochMs = nowMs) to ProductionTick(0, 0, 0, 0, 0, 0.0)
        }
        val elapsedHours = (nowMs - state.lastSeenEpochMs).toDouble() / 3_600_000.0
        val (produced, tick) = applyHours(state, elapsedHours)
        return produced.copy(lastSeenEpochMs = nowMs) to tick
    }

    fun clampWorkers(workers: Workers, population: Int): Workers {
        val values =
            mutableListOf(
                workers.farmers.coerceAtLeast(0),
                workers.woodcutters.coerceAtLeast(0),
                workers.miners.coerceAtLeast(0),
                workers.smiths.coerceAtLeast(0),
                workers.merchants.coerceAtLeast(0),
                workers.soldiers.coerceAtLeast(0)
            )
        var overflow = values.sum() - population.coerceAtLeast(0)
        var index = values.lastIndex
        while (overflow > 0 && index >= 0) {
            val drop = min(values[index], overflow)
            values[index] -= drop
            overflow -= drop
            index--
        }
        return Workers(
            farmers = values[0],
            woodcutters = values[1],
            miners = values[2],
            smiths = values[3],
            merchants = values[4],
            soldiers = values[5]
        )
    }
}
