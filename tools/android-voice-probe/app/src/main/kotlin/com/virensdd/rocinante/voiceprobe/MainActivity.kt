package com.virensdd.rocinante.voiceprobe

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.virensdd.rocinante.core.Attempt
import com.virensdd.rocinante.core.ProbeReport

/**
 * Throwaway probe: how well does the phone's own recognizer follow a Spanish
 * script, offline? Results are shown, logged under `VOZ` and can be shared.
 */
class MainActivity : Activity() {
    private lateinit var recognizer: SpanishRecognizer
    private lateinit var voice: SpanishVoice

    private lateinit var environmentView: TextView
    private lateinit var lineView: TextView
    private lateinit var liveView: TextView
    private lateinit var resultView: TextView
    private val actionButtons = mutableListOf<Button>()

    private val device = "Móvil: ${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE}"
    private var recognition = "consultando…"
    private var model = ""
    private var speech = "consultando…"

    private var index = 0
    private val attempts = mutableListOf<Attempt>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        recognizer = SpanishRecognizer(this)
        setContentView(buildScreen())
        voice = SpanishVoice(this) { speech = it; showEnvironment() }
        checkRecognition()
        showLine()
        if (!hasMicrophone()) requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 0)
    }

    override fun onDestroy() {
        recognizer.close()
        voice.close()
        super.onDestroy()
    }

    private fun checkRecognition() {
        if (!recognizer.isAvailable) {
            recognition = "este móvil no tiene reconocimiento en el dispositivo"
            return showEnvironment()
        }
        recognizer.checkSupport { recognition = it; showEnvironment() }
    }

    private fun attempt(withCue: Boolean) {
        if (!hasMicrophone()) return requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 0)
        if (!recognizer.isAvailable) return checkRecognition()
        val line = testLines[index]
        setBusy(true)
        resultView.text = ""
        if (!withCue) return listen(line, withCue = false)
        liveView.text = "Réplica: ${line.cue}"
        voice.speak(line.cue) { error ->
            if (error == null) {
                listen(line, withCue = true)
            } else {
                liveView.text = error
                setBusy(false)
            }
        }
    }

    private fun listen(line: TestLine, withCue: Boolean) {
        liveView.text = "Te escucho…"
        recognizer.listen(
            onPartial = { liveView.text = it },
            onDone = { heard ->
                val attempt = Attempt(line.text, heard.text, withCue, heard.readyMs, heard.settleMs, heard.error)
                attempts += attempt
                liveView.text = "Oído: ${heard.text.ifEmpty { "(nada)" }}"
                resultView.text = ProbeReport.summary(attempt)
                Log.i(TAG, "${ProbeReport.summary(attempt)} | ${line.text} | ${heard.text}")
                setBusy(false)
            },
        )
    }

    private fun share() {
        val report = ProbeReport.text(environment(), attempts)
        report.lines().forEach { Log.i(TAG, it) }
        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, report)
        startActivity(Intent.createChooser(send, "Compartir resultados"))
    }

    private fun environment() = listOf(
        device,
        "Reconocimiento es-ES: $recognition",
        "Voces: $speech",
    )

    private fun showEnvironment() {
        environmentView.text = (environment() + listOfNotNull(model.ifEmpty { null }?.let { "Modelo: $it" })).joinToString("\n")
    }

    private fun showLine() {
        val line = testLines[index]
        lineView.text = "${index + 1} de ${testLines.size} · ${line.kind}\n\n${line.text}"
        liveView.text = ""
        resultView.text = ""
    }

    private fun setBusy(busy: Boolean) = actionButtons.forEach { it.isEnabled = !busy }

    private fun hasMicrophone() =
        checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    // region Screen

    private fun buildScreen(): View {
        val padding = dp(20)
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(padding, padding, padding, padding)
        }
        environmentView = column.text(13f)
        column.button("Descargar español en el dispositivo") {
            if (!recognizer.isAvailable) return@button checkRecognition()
            recognizer.downloadModel { status ->
                model = status
                showEnvironment()
                if (status == "descargado") checkRecognition()
            }
        }
        lineView = column.text(20f)
        column.button("Escuchar mi línea") { attempt(withCue = false) }
        column.button("Darme la réplica y escuchar") { attempt(withCue = true) }
        liveView = column.text(17f)
        resultView = column.text(17f)
        column.button("Siguiente línea") {
            index = (index + 1) % testLines.size
            showLine()
        }
        column.button("Compartir resultados") { share() }

        return ScrollView(this).apply {
            addView(column)
            setOnApplyWindowInsetsListener { view, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                WindowInsets.CONSUMED
            }
        }
    }

    private fun LinearLayout.text(size: Float) = TextView(context).also {
        it.textSize = size
        it.setPadding(0, dp(12), 0, dp(12))
        it.setTextIsSelectable(true)
        addView(it)
    }

    private fun LinearLayout.button(label: String, onClick: () -> Unit) {
        val button = Button(context).apply {
            text = label
            isAllCaps = false
            setOnClickListener { onClick() }
        }
        actionButtons += button
        addView(button)
    }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()

    // endregion

    private companion object {
        const val TAG = "VOZ"
    }
}
