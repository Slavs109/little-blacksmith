package com.slavs109.littleblacksmith.game

import kotlinx.serialization.Serializable

const val SAVE_VERSION = 1
const val OFFLINE_CAP_HOURS = 8.0
const val MAX_BUILDING_LEVEL = 8
const val MAX_FORGE_TIER = 4
const val MAX_CHRONICLE = 80
const val MAX_MORALE = 100
const val MIN_MORALE = 0

@Serializable
enum class Season {
    SPRING,
    SUMMER,
    AUTUMN,
    WINTER
    ;

    fun next(): Season = when (this) {
        SPRING -> SUMMER
        SUMMER -> AUTUMN
        AUTUMN -> WINTER
        WINTER -> SPRING
    }

    val displayName: String
        get() =
            when (this) {
                SPRING -> "Spring"
                SUMMER -> "Summer"
                AUTUMN -> "Autumn"
                WINTER -> "Winter"
            }
}

@Serializable
enum class BuildingId {
    KEEP,
    FARMSTEAD,
    LUMBER_MILL,
    FORGE,
    MARKET,
    BARRACKS,
    GRANARY
}

@Serializable
enum class UnitType {
    INFANTRY,
    ARCHERS,
    CAVALRY
}

@Serializable
enum class Terrain {
    PLAINS,
    FOREST,
    HILLS,
    FORTRESS
}

@Serializable
enum class Stance {
    SHIELD_WALL,
    ARCHER_VOLLEY,
    FLANKING_CHARGE,
    RALLY
}

@Serializable
enum class BattlePhase {
    IDLE,
    FIGHTING,
    VICTORY,
    DEFEAT
}

@Serializable
data class Resources(
    val gold: Int = 90,
    val grain: Int = 48,
    val timber: Int = 36,
    val iron: Int = 16,
    val population: Int = 10,
    val housing: Int = 12,
    val morale: Int = 72
) {
    fun clamp(): Resources = copy(
        gold = gold.coerceAtLeast(0),
        grain = grain.coerceAtLeast(0),
        timber = timber.coerceAtLeast(0),
        iron = iron.coerceAtLeast(0),
        population = population.coerceAtLeast(0),
        housing = housing.coerceAtLeast(1),
        morale = morale.coerceIn(MIN_MORALE, MAX_MORALE)
    )
}

@Serializable
data class Workers(
    val farmers: Int = 3,
    val woodcutters: Int = 2,
    val miners: Int = 1,
    val smiths: Int = 1,
    val merchants: Int = 1,
    val soldiers: Int = 2
) {
    val total: Int
        get() = farmers + woodcutters + miners + smiths + merchants + soldiers
}

@Serializable
data class Army(
    val infantry: Int = 4,
    val archers: Int = 2,
    val cavalry: Int = 1
) {
    val total: Int
        get() = infantry + archers + cavalry

    fun count(type: UnitType): Int = when (type) {
        UnitType.INFANTRY -> infantry
        UnitType.ARCHERS -> archers
        UnitType.CAVALRY -> cavalry
    }

    fun withCount(type: UnitType, value: Int): Army {
        val safe = value.coerceAtLeast(0)
        return when (type) {
            UnitType.INFANTRY -> copy(infantry = safe)
            UnitType.ARCHERS -> copy(archers = safe)
            UnitType.CAVALRY -> copy(cavalry = safe)
        }
    }
}

@Serializable
data class ForgeTiers(
    val weapons: Int = 0,
    val armor: Int = 0
)

@Serializable
data class Territory(
    val id: String,
    val name: String,
    val terrain: Terrain,
    val garrison: Army,
    val tributeGold: Int,
    val tributeGrain: Int,
    val conquered: Boolean = false
)

@Serializable
data class DecreeChoice(
    val id: String,
    val label: String,
    val summary: String,
    val gold: Int = 0,
    val grain: Int = 0,
    val timber: Int = 0,
    val iron: Int = 0,
    val morale: Int = 0,
    val infantry: Int = 0,
    val archers: Int = 0,
    val cavalry: Int = 0,
    val diplomacy: Int = 0
)

@Serializable
data class Decree(
    val id: String,
    val title: String,
    val body: String,
    val season: Season?,
    val left: DecreeChoice,
    val right: DecreeChoice
)

@Serializable
data class BattleState(
    val territoryId: String,
    val round: Int = 1,
    val player: Army,
    val enemy: Army,
    val playerStance: Stance = Stance.SHIELD_WALL,
    val log: List<String> = emptyList(),
    val phase: BattlePhase = BattlePhase.FIGHTING,
    val seed: Long
)

@Serializable
data class GameSettings(
    val music: Boolean = true,
    val sfx: Boolean = true,
    val haptics: Boolean = true,
    val reducedMotion: Boolean = false
)

@Serializable
data class GameState(
    val version: Int = SAVE_VERSION,
    val kingdomName: String = "Crownfall",
    val year: Int = 1,
    val season: Season = Season.SPRING,
    val turn: Int = 1,
    val resources: Resources = Resources(),
    val buildings: Map<BuildingId, Int> = BuildingId.entries.associateWith { 1 },
    val workers: Workers = Workers(),
    val army: Army = Army(),
    val forge: ForgeTiers = ForgeTiers(),
    val territories: List<Territory> = GameCatalog.startingTerritories(),
    val chronicle: List<String> = listOf("The banners of Crownfall rise over a quiet valley."),
    val pendingDecree: Decree? = null,
    val battle: BattleState? = null,
    val diplomacy: Int = 50,
    val lastSeenEpochMs: Long = 0L,
    val rngSeed: Long = 109L,
    val settings: GameSettings = GameSettings(),
    val tutorialSeen: Boolean = false
) {
    fun buildingLevel(id: BuildingId): Int = buildings[id] ?: 1

    fun conqueredCount(): Int = territories.count { it.conquered }
}

data class UpgradeCost(
    val gold: Int,
    val timber: Int,
    val iron: Int,
    val grain: Int = 0
)

data class ProductionTick(
    val gold: Int,
    val grain: Int,
    val timber: Int,
    val iron: Int,
    val moraleDelta: Int,
    val hoursApplied: Double
)
