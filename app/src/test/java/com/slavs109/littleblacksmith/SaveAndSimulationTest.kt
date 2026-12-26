package com.slavs109.littleblacksmith

import com.google.common.truth.Truth.assertThat
import com.slavs109.littleblacksmith.game.BattlePhase
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.SaveCodec
import com.slavs109.littleblacksmith.game.Stance
import org.junit.Test

class SaveAndSimulationTest {
    @Test
    fun saveRoundTripPreservesKingdom() {
        var state = GameEngine.newGame(5_000L, seed = 55L)
        state = GameEngine.upgradeBuilding(
            state.copy(resources = state.resources.copy(gold = 500, timber = 400, iron = 200, grain = 200)),
            com.slavs109.littleblacksmith.game.BuildingId.FORGE
        )
        state = GameEngine.advanceSeason(state, 6_000L)
        val encoded = SaveCodec.encode(state)
        val decoded = SaveCodec.decodeOrNull(encoded)
        assertThat(decoded).isNotNull()
        assertThat(decoded!!.resources).isEqualTo(state.resources)
        assertThat(decoded.buildings).isEqualTo(state.buildings)
        assertThat(decoded.season).isEqualTo(state.season)
        assertThat(decoded.pendingDecree?.id).isEqualTo(state.pendingDecree?.id)
        assertThat(decoded.army).isEqualTo(state.army)
    }

    @Test
    fun corruptSaveFallsBackToNewGame() {
        val recovered = SaveCodec.decodeOrNew("{not-json", nowMs = 9_000L, seed = 1L)
        assertThat(recovered.kingdomName).isEqualTo("Crownfall")
        assertThat(recovered.resources.gold).isEqualTo(90)
        assertThat(SaveCodec.decodeOrNull("")).isNull()
        assertThat(SaveCodec.decodeOrNull("[]")).isNull()
        assertThat(SaveCodec.decodeOrNull("{\"gold\":1}")).isNull()
    }

    @Test
    fun sanitizeClampsImpossibleValues() {
        val dirty =
            GameEngine.newGame(1L).copy(
                resources = GameEngine.newGame(1L).resources.copy(gold = -20, morale = 400, population = 999),
                forge = com.slavs109.littleblacksmith.game.ForgeTiers(weapons = 99, armor = -3)
            )
        val clean = SaveCodec.sanitize(dirty)
        assertThat(clean.resources.gold).isEqualTo(0)
        assertThat(clean.resources.morale).isEqualTo(100)
        assertThat(clean.resources.population).isAtMost(clean.resources.housing)
        assertThat(clean.forge.weapons).isEqualTo(4)
        assertThat(clean.forge.armor).isEqualTo(0)
    }

    @Test
    fun thousandSeededBattlesAndSeasonsStayBounded() {
        var victories = 0
        var defeats = 0
        repeat(1000) { seed ->
            var state = GameEngine.newGame(1L, seed = seed.toLong() + 1L)
            repeat(4) {
                state = GameEngine.advanceSeason(state, 10L + it)
                val decree = state.pendingDecree
                if (decree != null) {
                    val choice = if (seed % 2 == 0) decree.left.id else decree.right.id
                    state = GameEngine.resolveDecree(state, choice)
                }
            }
            val target = state.territories[seed % state.territories.size].id
            state = GameEngine.startBattle(state, target)
            var guard = 0
            while (state.battle?.phase == BattlePhase.FIGHTING && guard < 12) {
                val stance = Stance.entries[seed % Stance.entries.size]
                state = GameEngine.setStance(state, stance)
                state = GameEngine.fightRound(state)
                guard++
            }
            when (state.battle?.phase) {
                BattlePhase.VICTORY -> victories++
                BattlePhase.DEFEAT -> defeats++
                else -> error("Battle $seed did not finish")
            }
            assertThat(state.resources.gold).isAtLeast(0)
            assertThat(state.resources.grain).isAtLeast(0)
            assertThat(state.resources.morale).isIn(0..100)
            assertThat(state.army.total).isAtLeast(0)
            assertThat(state.chronicle.size).isAtMost(80)
        }
        assertThat(victories + defeats).isEqualTo(1000)
        assertThat(victories).isGreaterThan(0)
        assertThat(defeats).isGreaterThan(0)
    }
}
