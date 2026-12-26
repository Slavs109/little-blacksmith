package com.slavs109.littleblacksmith

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.slavs109.littleblacksmith.audio.ProceduralAudio
import com.slavs109.littleblacksmith.audio.Sfx
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.GameSettings
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.Stance
import com.slavs109.littleblacksmith.game.UnitType
import com.slavs109.littleblacksmith.game.Workers
import com.slavs109.littleblacksmith.persist.GameStore
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class GameViewModel(application: Application) : AndroidViewModel(application) {
    private val store = GameStore(application)
    private val audio = ProceduralAudio()
    private val _state = MutableStateFlow(store.load(System.currentTimeMillis()))
    val state: StateFlow<GameState> = _state.asStateFlow()

    init {
        audio.applySettings(_state.value.settings)
    }

    fun onForeground() {
        mutate { GameEngine.applyOffline(it, System.currentTimeMillis()) }
        audio.applySettings(_state.value.settings)
    }

    fun onBackground() {
        persist()
        audio.stopAmbience()
    }

    fun upgrade(id: BuildingId) {
        mutate(Sfx.UPGRADE) { GameEngine.upgradeBuilding(it, id) }
    }

    fun forge(armor: Boolean) {
        mutate(Sfx.ANVIL) { GameEngine.upgradeForge(it, armor) }
    }

    fun workers(workers: Workers) {
        mutate { GameEngine.setWorkers(it, workers) }
    }

    fun recruit(type: UnitType) {
        mutate(Sfx.COIN) { GameEngine.recruit(it, type) }
    }

    fun holdCourt() {
        mutate(Sfx.UI) { GameEngine.advanceSeason(it, System.currentTimeMillis()) }
    }

    fun chooseDecree(choiceId: String) {
        mutate(Sfx.COIN) { GameEngine.resolveDecree(it, choiceId) }
    }

    fun march(territoryId: String) {
        mutate(Sfx.UI) { GameEngine.startBattle(it, territoryId) }
    }

    fun stance(stance: Stance) {
        mutate { GameEngine.setStance(it, stance) }
    }

    fun fight() {
        mutate(Sfx.CLASH) { GameEngine.fightRound(it) }
        val phase = _state.value.battle?.phase
        if (phase == com.slavs109.littleblacksmith.game.BattlePhase.VICTORY) {
            audio.play(Sfx.FANFARE)
        }
    }

    fun closeBattle() {
        mutate { GameEngine.closeBattle(it) }
    }

    fun updateSettings(settings: GameSettings) {
        mutate { GameEngine.updateSettings(it, settings) }
        audio.applySettings(settings)
    }

    fun markTutorialSeen() {
        mutate { it.copy(tutorialSeen = true) }
    }

    private fun mutate(sfx: Sfx? = null, block: (GameState) -> GameState) {
        val before = _state.value
        val after = block(before)
        _state.value = after
        if (sfx != null && after != before) {
            audio.play(sfx)
        }
        persist()
    }

    private fun persist() {
        viewModelScope.launch {
            store.save(_state.value.copy(lastSeenEpochMs = System.currentTimeMillis()))
        }
    }
}
