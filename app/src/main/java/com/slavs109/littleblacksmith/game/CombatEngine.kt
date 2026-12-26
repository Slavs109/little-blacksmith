package com.slavs109.littleblacksmith.game

import kotlin.math.max
import kotlin.math.roundToInt

object CombatEngine {
    fun triangleMultiplier(attacker: UnitType, defender: UnitType): Double = when (attacker) {
        UnitType.INFANTRY ->
            when (defender) {
                UnitType.CAVALRY -> 1.45
                UnitType.ARCHERS -> 0.75
                UnitType.INFANTRY -> 1.0
            }
        UnitType.ARCHERS ->
            when (defender) {
                UnitType.INFANTRY -> 1.45
                UnitType.CAVALRY -> 0.75
                UnitType.ARCHERS -> 1.0
            }
        UnitType.CAVALRY ->
            when (defender) {
                UnitType.ARCHERS -> 1.45
                UnitType.INFANTRY -> 0.75
                UnitType.CAVALRY -> 1.0
            }
    }

    fun terrainAttackMod(terrain: Terrain, type: UnitType): Double = when (terrain) {
        Terrain.PLAINS -> if (type == UnitType.CAVALRY) 1.20 else 1.0
        Terrain.FOREST -> if (type == UnitType.ARCHERS) 1.20 else if (type == UnitType.CAVALRY) 0.85 else 1.0
        Terrain.HILLS -> if (type == UnitType.INFANTRY) 1.15 else 1.0
        Terrain.FORTRESS -> if (type == UnitType.ARCHERS) 1.10 else 0.90
    }

    fun terrainDefenseMod(terrain: Terrain): Double = when (terrain) {
        Terrain.PLAINS -> 1.0
        Terrain.FOREST -> 1.08
        Terrain.HILLS -> 1.15
        Terrain.FORTRESS -> 1.30
    }

    fun forgeAttackBonus(weapons: Int): Double = 1.0 + weapons.coerceIn(0, MAX_FORGE_TIER) * 0.12

    fun forgeDefenseBonus(armor: Int): Double = 1.0 + armor.coerceIn(0, MAX_FORGE_TIER) * 0.10

    fun stanceAttackMod(stance: Stance, type: UnitType): Double = when (stance) {
        Stance.SHIELD_WALL -> if (type == UnitType.INFANTRY) 1.10 else 0.92
        Stance.ARCHER_VOLLEY -> if (type == UnitType.ARCHERS) 1.35 else 0.90
        Stance.FLANKING_CHARGE -> if (type == UnitType.CAVALRY) 1.35 else 0.90
        Stance.RALLY -> 1.08
    }

    fun stanceDefenseMod(stance: Stance): Double = when (stance) {
        Stance.SHIELD_WALL -> 1.25
        Stance.ARCHER_VOLLEY -> 0.92
        Stance.FLANKING_CHARGE -> 0.88
        Stance.RALLY -> 1.10
    }

    fun armyPower(army: Army, stance: Stance, terrain: Terrain, weapons: Int, armor: Int, attacking: Boolean): Double {
        val types = UnitType.entries
        var power = 0.0
        for (type in types) {
            val count = army.count(type)
            if (count <= 0) continue
            val role = if (attacking) stanceAttackMod(stance, type) else stanceDefenseMod(stance)
            val terrainMod = if (attacking) terrainAttackMod(terrain, type) else terrainDefenseMod(terrain)
            val gear = if (attacking) forgeAttackBonus(weapons) else forgeDefenseBonus(armor)
            power += count * 10.0 * role * terrainMod * gear
        }
        return power
    }

    fun matchupFactor(attacker: Army, defender: Army): Double {
        if (attacker.total == 0 || defender.total == 0) return 1.0
        var weighted = 0.0
        var weight = 0.0
        for (atk in UnitType.entries) {
            val aCount = attacker.count(atk)
            if (aCount == 0) continue
            for (def in UnitType.entries) {
                val dCount = defender.count(def)
                if (dCount == 0) continue
                val w = aCount * dCount.toDouble()
                weighted += triangleMultiplier(atk, def) * w
                weight += w
            }
        }
        return if (weight == 0.0) 1.0 else weighted / weight
    }

    fun chooseEnemyStance(enemy: Army, rng: SeededRng): Stance {
        val dominant =
            when {
                enemy.archers >= enemy.infantry && enemy.archers >= enemy.cavalry -> Stance.ARCHER_VOLLEY
                enemy.cavalry >= enemy.infantry && enemy.cavalry >= enemy.archers -> Stance.FLANKING_CHARGE
                else -> Stance.SHIELD_WALL
            }
        return if (rng.chance(0.25)) Stance.RALLY else dominant
    }

    fun applyCasualties(army: Army, losses: Int): Army {
        var remaining = losses.coerceAtLeast(0)
        var infantry = army.infantry
        var archers = army.archers
        var cavalry = army.cavalry
        val order = listOf(UnitType.INFANTRY, UnitType.ARCHERS, UnitType.CAVALRY)
        val counts = mutableMapOf(
            UnitType.INFANTRY to infantry,
            UnitType.ARCHERS to archers,
            UnitType.CAVALRY to cavalry
        )
        var guard = 0
        while (remaining > 0 && counts.values.sum() > 0 && guard < 500) {
            val type = order[guard % order.size]
            val current = counts.getValue(type)
            if (current > 0) {
                counts[type] = current - 1
                remaining--
            }
            guard++
        }
        infantry = counts.getValue(UnitType.INFANTRY)
        archers = counts.getValue(UnitType.ARCHERS)
        cavalry = counts.getValue(UnitType.CAVALRY)
        return Army(infantry, archers, cavalry)
    }

    fun resolveRound(battle: BattleState, terrain: Terrain, playerStance: Stance, forge: ForgeTiers, rng: SeededRng): BattleState {
        if (battle.phase != BattlePhase.FIGHTING) return battle
        val enemyStance = chooseEnemyStance(battle.enemy, rng)
        val playerAttack =
            armyPower(battle.player, playerStance, terrain, forge.weapons, forge.armor, attacking = true) *
                matchupFactor(battle.player, battle.enemy)
        val enemyAttack =
            armyPower(battle.enemy, enemyStance, terrain, weapons = 0, armor = 1, attacking = true) *
                matchupFactor(battle.enemy, battle.player)
        val playerDefense =
            armyPower(battle.player, playerStance, terrain, forge.weapons, forge.armor, attacking = false)
        val enemyDefense =
            armyPower(battle.enemy, enemyStance, terrain, weapons = 0, armor = 1, attacking = false)

        val varianceP = 0.90 + rng.nextDouble() * 0.20
        val varianceE = 0.90 + rng.nextDouble() * 0.20
        val enemyLosses =
            max(
                1,
                ((playerAttack * varianceP) / max(8.0, enemyDefense) * 1.6).roundToInt()
            ).coerceAtMost(battle.enemy.total)
        val playerLosses =
            max(
                0,
                ((enemyAttack * varianceE) / max(8.0, playerDefense) * 1.4).roundToInt()
            ).coerceAtMost(battle.player.total)

        val nextPlayer = applyCasualties(battle.player, playerLosses)
        val nextEnemy = applyCasualties(battle.enemy, enemyLosses)
        val logLine =
            "Round ${battle.round}: ${GameCatalog.stanceName(playerStance)} vs " +
                "${GameCatalog.stanceName(enemyStance)}. Crownfall lost $playerLosses, foe lost $enemyLosses."
        val phase =
            when {
                nextEnemy.total <= 0 -> BattlePhase.VICTORY
                nextPlayer.total <= 0 -> BattlePhase.DEFEAT
                battle.round >= 8 && nextPlayer.total >= nextEnemy.total -> BattlePhase.VICTORY
                battle.round >= 8 -> BattlePhase.DEFEAT
                else -> BattlePhase.FIGHTING
            }
        return battle.copy(
            round = battle.round + 1,
            player = nextPlayer,
            enemy = nextEnemy,
            playerStance = playerStance,
            log = (battle.log + logLine).takeLast(16),
            phase = phase
        )
    }
}
