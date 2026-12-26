package com.slavs109.littleblacksmith.persist

import android.content.Context
import com.slavs109.littleblacksmith.game.GameEngine
import com.slavs109.littleblacksmith.game.GameSettings
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.SaveCodec
import java.io.File

class GameStore(context: Context) {
    private val saveFile = File(context.filesDir, "crownfall-save.json")
    private val backupFile = File(context.filesDir, "crownfall-save.bak.json")
    private val settingsFile = File(context.filesDir, "crownfall-settings.json")

    fun load(nowMs: Long): GameState {
        val primary = readOrNull(saveFile)
        val decoded = SaveCodec.decodeOrNull(primary)
        if (decoded != null) {
            return GameEngine.applyOffline(decoded.copy(settings = loadSettings(decoded.settings)), nowMs)
        }
        val backup = SaveCodec.decodeOrNull(readOrNull(backupFile))
        if (backup != null) {
            return GameEngine.applyOffline(backup.copy(settings = loadSettings(backup.settings)), nowMs)
        }
        return GameEngine.newGame(nowMs).copy(settings = loadSettings(GameSettings()))
    }

    fun save(state: GameState) {
        val encoded = SaveCodec.encode(state)
        if (saveFile.exists()) {
            saveFile.copyTo(backupFile, overwrite = true)
        }
        val tmp = File(saveFile.parentFile, "crownfall-save.tmp")
        tmp.writeText(encoded)
        if (!tmp.renameTo(saveFile)) {
            saveFile.writeText(encoded)
            tmp.delete()
        }
        settingsFile.writeText(SaveCodec.json.encodeToString(GameSettings.serializer(), state.settings))
    }

    private fun loadSettings(fallback: GameSettings): GameSettings {
        val raw = readOrNull(settingsFile) ?: return fallback
        return try {
            SaveCodec.json.decodeFromString(GameSettings.serializer(), raw)
        } catch (_: Exception) {
            fallback
        }
    }

    private fun readOrNull(file: File): String? = try {
        if (file.exists()) file.readText() else null
    } catch (_: Exception) {
        null
    }
}
