package com.slavs109.littleblacksmith.audio

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import com.slavs109.littleblacksmith.game.GameSettings
import kotlin.concurrent.thread
import kotlin.math.sin

enum class Sfx {
    COIN,
    UPGRADE,
    ANVIL,
    CLASH,
    FANFARE,
    UI
}

class ProceduralAudio {
    @Volatile
    private var settings: GameSettings = GameSettings()

    @Volatile
    private var ambienceRunning = false

    private var ambienceThread: Thread? = null

    fun applySettings(next: GameSettings) {
        settings = next
        if (!next.music) {
            stopAmbience()
        } else {
            startAmbience()
        }
    }

    fun startAmbience() {
        if (!settings.music || ambienceRunning) return
        ambienceRunning = true
        ambienceThread =
            thread(name = "crownfall-ambience", isDaemon = true) {
                playToneLoop()
            }
    }

    fun stopAmbience() {
        ambienceRunning = false
        ambienceThread = null
    }

    fun play(sfx: Sfx) {
        if (!settings.sfx) return
        thread(name = "crownfall-sfx", isDaemon = true) {
            when (sfx) {
                Sfx.COIN -> playNotes(listOf(880.0, 1174.0), 70, 0.22)
                Sfx.UPGRADE -> playNotes(listOf(392.0, 523.0, 659.0), 90, 0.24)
                Sfx.ANVIL -> playNoiseBurst(90, 0.28, metallic = true)
                Sfx.CLASH -> playNoiseBurst(120, 0.30, metallic = true)
                Sfx.FANFARE -> playNotes(listOf(523.0, 659.0, 784.0, 1046.0), 110, 0.26)
                Sfx.UI -> playNotes(listOf(660.0), 40, 0.16)
            }
        }
    }

    private fun playToneLoop() {
        val sampleRate = 22050
        val minBuf =
            AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
        val track =
            AudioTrack
                .Builder()
                .setAudioAttributes(
                    AudioAttributes
                        .Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                ).setAudioFormat(
                    AudioFormat
                        .Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                ).setBufferSizeInBytes(minBuf * 2)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        track.play()
        var phase = 0.0
        val buf = ShortArray(1024)
        try {
            while (ambienceRunning && settings.music) {
                for (i in buf.indices) {
                    val t = phase / sampleRate
                    val drone = sin(2.0 * Math.PI * 110.0 * t) * 0.08
                    val fifth = sin(2.0 * Math.PI * 165.0 * t) * 0.04
                    val air = sin(2.0 * Math.PI * 0.25 * t) * 0.02
                    buf[i] = ((drone + fifth + air) * Short.MAX_VALUE).toInt().toShort()
                    phase++
                }
                track.write(buf, 0, buf.size)
            }
        } finally {
            track.stop()
            track.release()
        }
    }

    private fun playNotes(freqs: List<Double>, durationMs: Int, gain: Double) {
        val sampleRate = 22050
        val samplesPer = sampleRate * durationMs / 1000
        val pcm = ShortArray(samplesPer * freqs.size)
        var idx = 0
        for (freq in freqs) {
            for (i in 0 until samplesPer) {
                val env = 1.0 - i.toDouble() / samplesPer
                val sample = sin(2.0 * Math.PI * freq * i / sampleRate) * gain * env
                pcm[idx++] = (sample * Short.MAX_VALUE).toInt().toShort()
            }
        }
        playPcm(pcm, sampleRate)
    }

    private fun playNoiseBurst(durationMs: Int, gain: Double, metallic: Boolean) {
        val sampleRate = 22050
        val samples = sampleRate * durationMs / 1000
        val pcm = ShortArray(samples)
        var seed = 0xC0FFEE
        for (i in 0 until samples) {
            seed = seed * 1103515245 + 12345
            val noise = ((seed ushr 16) and 0x7fff) / 32768.0 * 2.0 - 1.0
            val env = 1.0 - i.toDouble() / samples
            val tone = if (metallic) sin(2.0 * Math.PI * 180.0 * i / sampleRate) * 0.4 else 0.0
            pcm[i] = ((noise * 0.6 + tone) * gain * env * Short.MAX_VALUE).toInt().toShort()
        }
        playPcm(pcm, sampleRate)
    }

    private fun playPcm(pcm: ShortArray, sampleRate: Int) {
        val track =
            AudioTrack
                .Builder()
                .setAudioAttributes(
                    AudioAttributes
                        .Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                ).setAudioFormat(
                    AudioFormat
                        .Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                ).setBufferSizeInBytes(pcm.size * 2)
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build()
        track.write(pcm, 0, pcm.size)
        track.play()
        Thread.sleep((pcm.size * 1000L / sampleRate) + 20)
        track.release()
    }
}
