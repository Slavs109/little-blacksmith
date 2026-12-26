package com.slavs109.littleblacksmith.game

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

object SaveCodec {
    val json: Json =
        Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
            prettyPrint = false
        }

    fun encode(state: GameState): String = json.encodeToString(state)

    fun decodeOrNull(raw: String?): GameState? {
        if (raw.isNullOrBlank()) return null
        if (!raw.contains("\"version\"") || !raw.contains("\"resources\"") || !raw.contains("\"kingdomName\"")) {
            return null
        }
        return try {
            val decoded = json.decodeFromString(GameState.serializer(), raw)
            sanitize(decoded)
        } catch (_: Exception) {
            null
        }
    }

    fun decodeOrNew(raw: String?, nowMs: Long, seed: Long = 109L): GameState = decodeOrNull(raw) ?: GameEngine.newGame(nowMs, seed)

    fun sanitize(state: GameState): GameState {
        val buildings =
            BuildingId.entries.associateWith { id ->
                (state.buildings[id] ?: 1).coerceIn(1, MAX_BUILDING_LEVEL)
            }
        val housing = EconomyEngine.housingFor(buildings.getValue(BuildingId.KEEP))
        val resources =
            state.resources
                .copy(
                    housing = housing,
                    population = state.resources.population.coerceIn(0, housing)
                ).clamp()
        val workers = EconomyEngine.clampWorkers(state.workers, resources.population)
        val territories =
            if (state.territories.size == GameCatalog.startingTerritories().size) {
                state.territories
            } else {
                GameCatalog.startingTerritories()
            }
        return state.copy(
            version = SAVE_VERSION,
            buildings = buildings,
            resources = resources,
            workers = workers,
            forge =
            ForgeTiers(
                weapons = state.forge.weapons.coerceIn(0, MAX_FORGE_TIER),
                armor = state.forge.armor.coerceIn(0, MAX_FORGE_TIER)
            ),
            territories = territories,
            chronicle = state.chronicle.takeLast(MAX_CHRONICLE),
            diplomacy = state.diplomacy.coerceIn(0, 100)
        )
    }
}
