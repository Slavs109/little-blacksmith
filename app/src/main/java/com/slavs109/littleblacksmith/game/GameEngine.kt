package com.slavs109.littleblacksmith.game

object GameEngine {
    fun newGame(nowMs: Long, seed: Long = 109L): GameState = SaveCodec.sanitize(
        GameState(
            lastSeenEpochMs = nowMs,
            rngSeed = seed,
            resources =
            Resources(
                housing = EconomyEngine.housingFor(1)
            )
        )
    )

    fun appendChronicle(state: GameState, line: String): GameState =
        state.copy(chronicle = (state.chronicle + line).takeLast(MAX_CHRONICLE))

    fun upgradeBuilding(state: GameState, id: BuildingId): GameState {
        val level = state.buildingLevel(id)
        if (level >= MAX_BUILDING_LEVEL) return state
        val cost = EconomyEngine.upgradeCost(id, level)
        if (!EconomyEngine.canAfford(state.resources, cost)) return state
        val buildings = state.buildings.toMutableMap()
        buildings[id] = level + 1
        val housing = EconomyEngine.housingFor(buildings.getValue(BuildingId.KEEP))
        val next =
            state.copy(
                buildings = buildings,
                resources =
                EconomyEngine
                    .spend(state.resources, cost)
                    .copy(housing = housing)
                    .clamp()
            )
        return appendChronicle(next, "${GameCatalog.buildingName(id)} rises to level ${level + 1}.")
    }

    fun upgradeForge(state: GameState, armor: Boolean): GameState {
        val current = if (armor) state.forge.armor else state.forge.weapons
        if (current >= MAX_FORGE_TIER) return state
        if (state.buildingLevel(BuildingId.FORGE) < current + 1) return state
        val cost = EconomyEngine.forgeCost(current, armor)
        if (!EconomyEngine.canAfford(state.resources, cost)) return state
        val forge =
            if (armor) {
                state.forge.copy(armor = current + 1)
            } else {
                state.forge.copy(weapons = current + 1)
            }
        val label = if (armor) "Armor" else "Weapons"
        return appendChronicle(
            state.copy(resources = EconomyEngine.spend(state.resources, cost), forge = forge),
            "$label tempered to tier ${current + 1} at the Blacksmith Forge."
        )
    }

    fun setWorkers(state: GameState, workers: Workers): GameState =
        state.copy(workers = EconomyEngine.clampWorkers(workers, state.resources.population))

    fun recruit(state: GameState, type: UnitType): GameState {
        val cap = EconomyEngine.armyCap(state.buildingLevel(BuildingId.BARRACKS), state.workers.soldiers)
        if (state.army.total >= cap) return state
        val goldCost =
            when (type) {
                UnitType.INFANTRY -> 8
                UnitType.ARCHERS -> 10
                UnitType.CAVALRY -> 16
            }
        val grainCost = 4
        if (state.resources.gold < goldCost || state.resources.grain < grainCost) return state
        val army = state.army.withCount(type, state.army.count(type) + 1)
        return appendChronicle(
            state.copy(
                army = army,
                resources =
                state.resources
                    .copy(
                        gold = state.resources.gold - goldCost,
                        grain = state.resources.grain - grainCost
                    ).clamp()
            ),
            "${GameCatalog.unitName(type)} take the Crownfall oath."
        )
    }

    fun advanceSeason(state: GameState, nowMs: Long): GameState {
        if (state.pendingDecree != null || state.battle?.phase == BattlePhase.FIGHTING) return state
        val (produced, tick) = EconomyEngine.applyHours(state, 1.0)
        val nextSeason = produced.season.next()
        val year = if (nextSeason == Season.SPRING) produced.year + 1 else produced.year
        val rng = SeededRng(produced.rngSeed xor (produced.turn.toLong() * 31L))
        val pool =
            GameCatalog.decrees().filter { it.season == null || it.season == nextSeason }
        val decree = pool[rng.nextInt(pool.size)]
        val advanced =
            produced.copy(
                season = nextSeason,
                year = year,
                turn = produced.turn + 1,
                pendingDecree = decree,
                lastSeenEpochMs = nowMs,
                rngSeed = rng.nextLong()
            )
        return appendChronicle(
            advanced,
            "${nextSeason.displayName} of year $year. Stores change by " +
                "${tick.gold} gold, ${tick.grain} grain, ${tick.timber} timber, ${tick.iron} iron."
        )
    }

    fun resolveDecree(state: GameState, choiceId: String): GameState {
        val decree = state.pendingDecree ?: return state
        val choice =
            when (choiceId) {
                decree.left.id -> decree.left
                decree.right.id -> decree.right
                else -> return state
            }
        val resources =
            state.resources
                .copy(
                    gold = state.resources.gold + choice.gold,
                    grain = state.resources.grain + choice.grain,
                    timber = state.resources.timber + choice.timber,
                    iron = state.resources.iron + choice.iron,
                    morale = state.resources.morale + choice.morale
                ).clamp()
        val army =
            Army(
                infantry = (state.army.infantry + choice.infantry).coerceAtLeast(0),
                archers = (state.army.archers + choice.archers).coerceAtLeast(0),
                cavalry = (state.army.cavalry + choice.cavalry).coerceAtLeast(0)
            )
        val next =
            state.copy(
                pendingDecree = null,
                resources = resources,
                army = army,
                diplomacy = (state.diplomacy + choice.diplomacy).coerceIn(0, 100)
            )
        return appendChronicle(next, "${decree.title}: ${choice.label}. ${choice.summary}")
    }

    fun startBattle(state: GameState, territoryId: String): GameState {
        if (state.battle?.phase == BattlePhase.FIGHTING) return state
        val territory = state.territories.find { it.id == territoryId } ?: return state
        if (territory.conquered) return state
        if (state.army.total <= 0) return state
        val battle =
            BattleState(
                territoryId = territory.id,
                player = state.army,
                enemy = territory.garrison,
                log = listOf("The host of Crownfall marches on ${territory.name} (${GameCatalog.terrainName(territory.terrain)})."),
                seed = state.rngSeed xor territory.id.hashCode().toLong()
            )
        return appendChronicle(state.copy(battle = battle), "Banners march toward ${territory.name}.")
    }

    fun setStance(state: GameState, stance: Stance): GameState {
        val battle = state.battle ?: return state
        if (battle.phase != BattlePhase.FIGHTING) return state
        return state.copy(battle = battle.copy(playerStance = stance))
    }

    fun fightRound(state: GameState): GameState {
        val battle = state.battle ?: return state
        if (battle.phase != BattlePhase.FIGHTING) return state
        val territory = state.territories.find { it.id == battle.territoryId } ?: return state
        val rng = SeededRng(battle.seed + battle.round * 17L)
        val resolved = CombatEngine.resolveRound(battle, territory.terrain, battle.playerStance, state.forge, rng)
        var next = state.copy(battle = resolved, army = resolved.player, rngSeed = rng.nextLong())
        if (resolved.phase == BattlePhase.VICTORY) {
            next = applyVictory(next, territory)
        } else if (resolved.phase == BattlePhase.DEFEAT) {
            next =
                appendChronicle(
                    next.copy(
                        resources = next.resources.copy(morale = next.resources.morale - 8).clamp()
                    ),
                    "The host falls back from ${territory.name}."
                )
        }
        return next
    }

    fun closeBattle(state: GameState): GameState = state.copy(battle = null)

    fun applyOffline(state: GameState, nowMs: Long): GameState {
        val (produced, tick) = EconomyEngine.applyOffline(state, nowMs)
        if (tick.hoursApplied < 0.05) return produced
        val hours = String.format(java.util.Locale.US, "%.1f", tick.hoursApplied)
        return appendChronicle(
            produced,
            "While the court slept ($hours h), stores changed by ${tick.gold} gold, ${tick.grain} grain."
        )
    }

    fun updateSettings(state: GameState, settings: GameSettings): GameState = state.copy(settings = settings)

    private fun applyVictory(state: GameState, territory: Territory): GameState {
        val territories =
            state.territories.map {
                if (it.id == territory.id) it.copy(conquered = true) else it
            }
        val resources =
            state.resources
                .copy(
                    gold = state.resources.gold + territory.tributeGold,
                    grain = state.resources.grain + territory.tributeGrain,
                    morale = state.resources.morale + 6
                ).clamp()
        return appendChronicle(
            state.copy(territories = territories, resources = resources, diplomacy = (state.diplomacy - 3).coerceAtLeast(0)),
            "${territory.name} swears tribute: ${territory.tributeGold} gold and ${territory.tributeGrain} grain."
        )
    }
}
