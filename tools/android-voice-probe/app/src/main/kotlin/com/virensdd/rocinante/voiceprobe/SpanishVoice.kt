package com.virensdd.rocinante.voiceprobe

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener

/** Reads cues aloud with an offline Castilian voice. Use from the main thread. */
class SpanishVoice(private val context: Context, private val onReady: (String) -> Unit) {
    private var onFinished: ((String?) -> Unit)? = null
    private var usable = false
    private val engine: TextToSpeech = TextToSpeech(context) { status ->
        // Posted: the engine may answer before this constructor has returned.
        context.mainExecutor.execute { configure(status) }
    }

    fun speak(text: String, onFinished: (error: String?) -> Unit) {
        if (!usable) return onFinished("no hay voz es-ES sin conexión")
        this.onFinished = onFinished
        if (engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "cue") != TextToSpeech.SUCCESS) {
            finish("no se pudo leer la réplica")
        }
    }

    fun close() {
        onFinished = null
        engine.shutdown()
    }

    private fun configure(status: Int) {
        if (status != TextToSpeech.SUCCESS) return onReady("no hay motor de voz")
        val offline = engine.voices.orEmpty().filter {
            it.locale.language == "es" && it.locale.country in setOf("ES", "ESP") &&
                !it.isNetworkConnectionRequired &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
        }
        val best = offline.maxByOrNull { it.quality }
            ?: return onReady("ninguna voz es-ES sin conexión")
        engine.voice = best
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String) = Unit
            override fun onDone(utteranceId: String) = post(null)

            @Deprecated("Superseded by onError(String, Int)")
            override fun onError(utteranceId: String) = post("no se pudo leer la réplica")
            override fun onError(utteranceId: String, errorCode: Int) = post("no se pudo leer la réplica ($errorCode)")
        })
        usable = true
        onReady("${offline.size} voces es-ES sin conexión; en uso ${best.name}")
    }

    private fun post(error: String?) = context.mainExecutor.execute { finish(error) }

    private fun finish(error: String?) {
        val callback = onFinished
        onFinished = null
        callback?.invoke(error)
    }
}
