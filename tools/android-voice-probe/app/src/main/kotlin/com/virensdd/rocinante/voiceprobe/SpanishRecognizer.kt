package com.virensdd.rocinante.voiceprobe

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import android.speech.ModelDownloadListener
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer

/** What one listening session produced. */
data class Heard(val text: String, val readyMs: Long?, val settleMs: Long?, val error: String?)

/**
 * On-device Spanish recognition only: there is no fallback to the online
 * recognizer, because Rocinante promises that the voice never leaves the phone.
 * Use from the main thread.
 */
class SpanishRecognizer(private val context: Context) {
    private var recognizer: SpeechRecognizer? = null

    val isAvailable: Boolean get() = SpeechRecognizer.isOnDeviceRecognitionAvailable(context)

    private val intent: Intent
        get() = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, LANGUAGE)
            .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            // Same silence as the iOS app. Recognizers may ignore it, which is worth knowing.
            .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, SILENCE_MS)
            .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, SILENCE_MS)

    fun checkSupport(onResult: (String) -> Unit) {
        fresh().checkRecognitionSupport(intent, context.mainExecutor, object : RecognitionSupportCallback {
            override fun onSupportResult(support: RecognitionSupport) = onResult(
                "instalados: ${spanish(support.installedOnDeviceLanguages)}; " +
                    "descargándose: ${spanish(support.pendingOnDeviceLanguages)}; " +
                    "descargables: ${spanish(support.supportedOnDeviceLanguages)}",
            )

            override fun onError(error: Int) = onResult("no se pudo consultar (${errorName(error)})")
        })
    }

    fun downloadModel(onStatus: (String) -> Unit) {
        fresh().triggerModelDownload(intent, context.mainExecutor, object : ModelDownloadListener {
            override fun onProgress(completedPercent: Int) = onStatus("descargando, $completedPercent %")
            override fun onSuccess() = onStatus("descargado")
            override fun onScheduled() = onStatus("descarga programada por el sistema")
            override fun onError(error: Int) = onStatus("falló la descarga (${errorName(error)})")
        })
    }

    fun listen(onPartial: (String) -> Unit, onDone: (Heard) -> Unit) {
        val startedAt = SystemClock.elapsedRealtime()
        var readyMs: Long? = null
        var lastText = ""
        var lastChangeAt: Long? = null
        var finished = false

        fun finish(text: String, error: String?) {
            if (finished) return
            finished = true
            val settleMs = lastChangeAt?.let { SystemClock.elapsedRealtime() - it }
            onDone(Heard(text.ifEmpty { lastText }, readyMs, settleMs, error))
        }

        val session = fresh()
        session.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                readyMs = SystemClock.elapsedRealtime() - startedAt
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val text = best(partialResults)
                if (text.isEmpty() || text == lastText) return
                lastText = text
                lastChangeAt = SystemClock.elapsedRealtime()
                onPartial(text)
            }

            override fun onResults(results: Bundle?) = finish(best(results), error = null)
            override fun onError(error: Int) = finish("", errorName(error))
            override fun onBeginningOfSpeech() = Unit
            override fun onRmsChanged(rmsdB: Float) = Unit
            override fun onBufferReceived(buffer: ByteArray?) = Unit
            override fun onEndOfSpeech() = Unit
            override fun onEvent(eventType: Int, params: Bundle?) = Unit
        })
        session.startListening(intent)
    }

    fun close() {
        recognizer?.destroy()
        recognizer = null
    }

    /** A new recognizer each time, so late callbacks from an old session can't reach a new one. */
    private fun fresh(): SpeechRecognizer {
        close()
        return SpeechRecognizer.createOnDeviceSpeechRecognizer(context).also { recognizer = it }
    }

    private fun best(results: Bundle?): String =
        results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()

    private fun spanish(tags: List<String>): String =
        tags.filter { it.startsWith("es") }.sorted().joinToString().ifEmpty { "ninguno en español" }

    private fun errorName(code: Int): String = when (code) {
        SpeechRecognizer.ERROR_NO_MATCH -> "no ha entendido nada"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "no ha oído voz"
        SpeechRecognizer.ERROR_AUDIO -> "error de audio"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "falta el permiso del micrófono"
        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED -> "es-ES no está disponible en este reconocedor"
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "falta descargar es-ES"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "reconocedor ocupado"
        SpeechRecognizer.ERROR_SERVER_DISCONNECTED -> "el servicio de voz se ha cerrado"
        SpeechRecognizer.ERROR_CANNOT_CHECK_SUPPORT -> "el servicio no permite consultarlo"
        else -> "error $code"
    }

    private companion object {
        const val LANGUAGE = "es-ES"
        const val SILENCE_MS = 1500L
    }
}
