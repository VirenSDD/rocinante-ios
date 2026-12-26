package com.virensdd.rocinante.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Same cases as `WordSimilarityTests.swift`, so both platforms agree. */
class WordMatchTest {
    @Test
    fun identicalLineIsAPerfectMatch() {
        val line = "no estoy en barcelona estoy aquí leches"
        assertEquals(1.0, WordMatch.similarity(line, line))
    }

    @Test
    fun accentsAreIgnored() = assertEquals(1.0, WordMatch.similarity("qué hora es", "que hora es"))

    @Test
    fun oneWrongWordInTenPasses() {
        val score = WordMatch.similarity(
            "la ventura va guiando nuestras cosas mejor de lo que",
            "la ventura va guiando nuestras cosas mucho de lo que",
        )
        assertEquals(0.9, score, 0.0001)
        assertTrue(score >= WordMatch.THRESHOLD)
    }

    @Test
    fun missingHalfTheLineFails() = assertTrue(
        WordMatch.similarity(
            "qué pasa qué hora es qué haces aquí pero tú no estabas en barcelona",
            "qué pasa qué hora es qué haces aquí",
        ) < WordMatch.THRESHOLD,
    )

    @Test
    fun aDifferentLineFails() = assertTrue(
        WordMatch.similarity("calla que le vas a despertar", "buenos días a todos") < WordMatch.THRESHOLD,
    )

    @Test
    fun emptyInputIsZero() {
        assertEquals(0.0, WordMatch.similarity("", "hola"))
        assertEquals(0.0, WordMatch.similarity("hola", ""))
    }

    @Test
    fun scriptPunctuationAndCapitalsAreIgnored() =
        assertEquals(1.0, WordMatch.similarity("¡María! ¡María! ¿Quién es éste?", "maría maría quién es este"))

    @Test
    fun punctuationWithoutASpaceSplitsWords() =
        assertEquals(listOf("despertar", "lo"), WordMatch.words("despertar...?¡Lo"))
}
