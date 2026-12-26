package com.virensdd.rocinante.core

import java.text.Normalizer

/** Kotlin port of `WordMatchComparisonService` in rocinante-ios. Keep both in step. */
object WordMatch {
    /** The rehearsal accepts a line from this score up. */
    const val THRESHOLD = 0.80

    private val punctuation = Regex("[\\p{P}\\p{S}]")
    private val accents = Regex("\\p{M}+")
    private val whitespace = Regex("\\s+")

    /** 1 − (word edit distance ÷ longer line's word count); 0 when either side is empty. */
    fun similarity(expected: String, spoken: String): Double {
        val a = words(expected)
        val b = words(spoken)
        if (a.isEmpty() || b.isEmpty()) return 0.0

        var previous = IntArray(b.size + 1) { it }
        var current = IntArray(b.size + 1)
        for (i in 1..a.size) {
            current[0] = i
            for (j in 1..b.size) {
                val cost = if (a[i - 1] == b[j - 1]) 0 else 1
                current[j] = minOf(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            previous = current.also { current = previous }
        }
        return 1.0 - previous[b.size].toDouble() / maxOf(a.size, b.size)
    }

    /** Comparable words: lowercase, without punctuation or accents. */
    fun words(text: String): List<String> =
        Normalizer.normalize(text.replace(punctuation, " "), Normalizer.Form.NFD)
            .replace(accents, "")
            .lowercase()
            .split(whitespace)
            .filter { it.isNotEmpty() }
}
