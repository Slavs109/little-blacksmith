package com.slavs109.littleblacksmith.game

/**
 * Deterministic xorshift64* generator so tests and battle replays stay stable.
 */
class SeededRng(seed: Long) {
    private var state: Long = if (seed == 0L) 0x9E3779B97F4A7C15UL.toLong() else seed

    fun nextLong(): Long {
        var x = state
        x = x xor (x ushr 12)
        x = x xor (x shl 25)
        x = x xor (x ushr 27)
        state = x
        return x * 0x2545F4914F6CDD1DL
    }

    fun nextInt(bound: Int): Int {
        require(bound > 0) { "bound must be positive" }
        val value = nextLong() ushr 1
        return (value % bound).toInt()
    }

    fun nextDouble(): Double {
        val bits = nextLong() ushr 11
        return bits.toDouble() / (1L shl 53).toDouble()
    }

    fun chance(probability: Double): Boolean = nextDouble() < probability

    fun fork(salt: Long): SeededRng = SeededRng(state xor salt)
}
