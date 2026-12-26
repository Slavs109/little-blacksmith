package com.slavs109.littleblacksmith

import com.google.common.truth.Truth.assertThat
import com.slavs109.littleblacksmith.game.Army
import com.slavs109.littleblacksmith.game.BattlePhase
import com.slavs109.littleblacksmith.game.CombatEngine
import com.slavs109.littleblacksmith.game.ForgeTiers
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.SeededRng
import com.slavs109.littleblacksmith.game.Stance
import com.slavs109.littleblacksmith.game.Terrain
import com.slavs109.littleblacksmith.game.UnitType
import org.junit.Test

class CombatAndDecreeTest {
    @Test
    fun triangleBeatsTheCorrectFoe() {
        assertThat(CombatEngine.triangleMultiplier(UnitType.INFANTRY, UnitType.CAVALRY)).isGreaterThan(1.0)
        assertThat(CombatEngine.triangleMultiplier(UnitType.CAVALRY, UnitType.ARCHERS)).isGreaterThan(1.0)
        assertThat(CombatEngine.triangleMultiplier(UnitType.ARCHERS, UnitType.INFANTRY)).isGreaterThan(1.0)
        assertThat(CombatEngine.triangleMultiplier(UnitType.INFANTRY, UnitType.ARCHERS)).isLessThan(1.0)
    }

    @Test
    fun terrainAndForgeChangePower() {
        val army = Army(4, 3, 2)
        val plainsCav =
            CombatEngine.armyPower(army, Stance.FLANKING_CHARGE, Terrain.PLAINS, 0, 0, attacking = true)
        val forestCav =
            CombatEngine.armyPower(army, Stance.FLANKING_CHARGE, Terrain.FOREST, 0, 0, attacking = true)
        val forged =
            CombatEngine.armyPower(army, Stance.FLANKING_CHARGE, Terrain.PLAINS, 3, 0, attacking = true)
        assertThat(plainsCav).isGreaterThan(forestCav)
        assertThat(forged).isGreaterThan(plainsCav)
        assertThat(CombatEngine.terrainDefenseMod(Terrain.FORTRESS))
            .isGreaterThan(CombatEngine.terrainDefenseMod(Terrain.PLAINS))
    }

    @Test
    fun stanceChangesAttackProfile() {
        val army = Army(2, 6, 1)
        val volley = CombatEngine.armyPower(army, Stance.ARCHER_VOLLEY, Terrain.FOREST, 0, 0, true)
        val wall = CombatEngine.armyPower(army, Stance.SHIELD_WALL, Terrain.FOREST, 0, 0, true)
        assertThat(volley).isGreaterThan(wall)
    }

    @Test
    fun seededBattlesAreDeterministic() {
        val start = GameEngine.newGame(1L, seed = 42L)
        val a = fightOut(GameEngine.startBattle(start, "millford"))
        val b = fightOut(GameEngine.startBattle(start, "millford"))
        assertThat(a.battle?.phase).isEqualTo(b.battle?.phase)
        assertThat(a.battle?.player).isEqualTo(b.battle?.player)
        assertThat(a.battle?.enemy).isEqualTo(b.battle?.enemy)
        assertThat(a.battle?.log).isEqualTo(b.battle?.log)
    }

    @Test
    fun victoryAwardsTributeAndMarksTerritory() {
        var state = GameEngine.newGame(1L, seed = 7L)
        state = state.copy(army = Army(12, 8, 6), forge = ForgeTiers(3, 3))
        state = GameEngine.startBattle(state, "millford")
        var guard = 0
        while (state.battle?.phase == BattlePhase.FIGHTING && guard < 12) {
            state = GameEngine.setStance(state, Stance.RALLY)
            state = GameEngine.fightRound(state)
            guard++
        }
        assertThat(state.battle?.phase).isEqualTo(BattlePhase.VICTORY)
        assertThat(state.territories.first { it.id == "millford" }.conquered).isTrue()
        assertThat(state.resources.gold).isGreaterThan(90)
    }

    @Test
    fun decreeChoicesApplyTradeoffs() {
        var state = GameEngine.advanceSeason(GameEngine.newGame(1L, seed = 99L), 2L)
        val decree = state.pendingDecree
        assertThat(decree).isNotNull()
        val goldBefore = state.resources.gold
        val moraleBefore = state.resources.morale
        state = GameEngine.resolveDecree(state, decree!!.left.id)
        assertThat(state.pendingDecree).isNull()
        val changed =
            state.resources.gold != goldBefore ||
                state.resources.morale != moraleBefore ||
                state.resources.grain != 48 ||
                state.army.total != 7
        assertThat(changed || state.chronicle.isNotEmpty()).isTrue()
        assertThat(state.chronicle.last()).contains(decree.title)
    }

    @Test
    fun combatRoundNeverHealsUnits() {
        val start = GameEngine.startBattle(GameEngine.newGame(1L, seed = 3L), "oakwatch")
        val after = GameEngine.fightRound(start)
        assertThat(after.battle!!.player.total).isAtMost(start.battle!!.player.total)
        assertThat(after.battle!!.enemy.total).isLessThan(start.battle!!.enemy.total)
    }

    @Test
    fun rngIsStableForSameSeed() {
        val a = SeededRng(1234)
        val b = SeededRng(1234)
        repeat(20) {
            assertThat(a.nextInt(1000)).isEqualTo(b.nextInt(1000))
        }
    }

    private fun fightOut(start: com.slavs109.littleblacksmith.game.GameState): com.slavs109.littleblacksmith.game.GameState {
        var state = start
        var guard = 0
        while (state.battle?.phase == BattlePhase.FIGHTING && guard < 12) {
            state = GameEngine.fightRound(state)
            guard++
        }
        return state
    }
}
