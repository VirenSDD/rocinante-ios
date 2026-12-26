package com.virensdd.rocinante.core

import java.util.Locale

/** One attempt at saying a line. Times are null when that moment never came. */
data class Attempt(
    val expected: String,
    val heard: String,
    val withCue: Boolean,
    /** From asking to listen until the microphone was open. */
    val readyMs: Long? = null,
    /** From the last change in the live text until the final result. */
    val settleMs: Long? = null,
    val error: String? = null,
) {
    val score: Double get() = WordMatch.similarity(expected, heard)
    val accepted: Boolean get() = error == null && score >= WordMatch.THRESHOLD
}

object ProbeReport {
    fun text(environment: List<String>, attempts: List<Attempt>): String = buildString {
        appendLine("Rocinante: prueba de voz en Android")
        environment.forEach { appendLine(it) }
        appendLine()
        appendLine("Aceptadas: ${attempts.count { it.accepted }} de ${attempts.size}")
        attempts.forEachIndexed { index, attempt ->
            appendLine()
            appendLine("${index + 1}. ${summary(attempt)}")
            appendLine("   Guion: ${attempt.expected}")
            appendLine("   Oído:  ${attempt.heard.ifEmpty { "(nada)" }}")
        }
    }

    fun summary(attempt: Attempt): String = listOfNotNull(
        if (attempt.accepted) "ACEPTADA" else "NO ACEPTADA",
        "${String.format(Locale.ROOT, "%.0f", attempt.score * 100)} %",
        attempt.readyMs?.let { "micro en $it ms" },
        attempt.settleMs?.let { "resultado en $it ms" },
        "con réplica".takeIf { attempt.withCue },
        attempt.error,
    ).joinToString(" · ")
}
