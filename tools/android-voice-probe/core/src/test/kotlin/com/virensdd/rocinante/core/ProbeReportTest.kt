package com.virensdd.rocinante.core

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertFalse

class ProbeReportTest {
    private val good = Attempt("¿Qué gigantes?", "qué gigantes", withCue = true, readyMs = 120, settleMs = 640)

    @Test
    fun countsAcceptedAttemptsAndShowsTimes() {
        val report = ProbeReport.text(listOf("Móvil: X"), listOf(good, good.copy(heard = "")))
        assertContains(report, "Aceptadas: 1 de 2")
        assertContains(report, "ACEPTADA · 100 % · micro en 120 ms · resultado en 640 ms · con réplica")
        assertContains(report, "(nada)")
    }

    @Test
    fun anErrorIsNeverAccepted() = assertFalse(good.copy(error = "sin voz").accepted)
}
