package com.auraday.auraday

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.NotificationCompat
import java.util.Locale

/**
 * Opt-in, transparent on-device Wake Word ("Hey Koshira" or custom phrase)
 * foreground microphone service on Android.
 * - Shows a clear persistent notification whenever active.
 * - Prefers 100% offline speech recognition (`EXTRA_PREFER_OFFLINE = true`).
 * - Gracefully yields the microphone during active phone calls or ringtone.
 */
class KoshiraWakeWordService : Service() {
    companion object {
        const val CHANNEL_ID = "koshira_wake_word_channel"
        const val NOTIFICATION_ID = 5105
        const val ACTION_START = "com.koshira.app.START_WAKE_WORD"
        const val ACTION_STOP = "com.koshira.app.STOP_WAKE_WORD"
        const val EXTRA_WAKE_PHRASE = "wake_phrase"

        @Volatile
        var isRunning: Boolean = false
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var speechRecognizer: SpeechRecognizer? = null
    private var wakePhraseLower: String = "hey koshira"
    private var wakePhraseDisplay: String = "Hey Koshira"
    private var active: Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopListeningInternal()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START, null -> {
                val phrase = intent?.getStringExtra(EXTRA_WAKE_PHRASE)?.trim()
                if (!phrase.isNullOrEmpty()) {
                    wakePhraseDisplay = phrase
                    wakePhraseLower = phrase.lowercase(Locale.getDefault())
                }
                startForegroundWithNotification()
                active = true
                isRunning = true
                mainHandler.post { startRecognizerCycle() }
            }
        }
        return START_STICKY
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Koshira Wake Word Listener",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shown transparently while Koshira listens for your wake phrase."
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(ch)
        }
    }

    private fun startForegroundWithNotification() {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPi = PendingIntent.getActivity(
            this, 5106, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = Intent(this, KoshiraWakeWordService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPi = PendingIntent.getService(
            this, 5107, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notif: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Koshira Hands-Free Active")
            .setContentText("Listening on-device for \"$wakePhraseDisplay\"")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(openPi)
            .addAction(0, "Stop", stopPi)
            .build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(
                    NOTIFICATION_ID,
                    notif,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                )
            } else {
                startForeground(NOTIFICATION_ID, notif)
            }
        } catch (_: Exception) {
        }
    }

    private fun isPhoneCallActive(): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.mode == AudioManager.MODE_IN_CALL ||
                am.mode == AudioManager.MODE_IN_COMMUNICATION ||
                am.mode == AudioManager.MODE_RINGTONE
        } catch (_: Exception) {
            false
        }
    }

    private fun scheduleRestart(delayMs: Long = 700L) {
        if (!active) return
        mainHandler.removeCallbacks(restartRunnable)
        mainHandler.postDelayed(restartRunnable, delayMs)
    }

    private val restartRunnable = Runnable {
        if (active) startRecognizerCycle()
    }

    private fun startRecognizerCycle() {
        if (!active) return
        if (isPhoneCallActive()) {
            // Gracefully yield microphone while user is on a call
            destroyRecognizer()
            scheduleRestart(3000L)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            scheduleRestart(5000L)
            return
        }

        destroyRecognizer()
        try {
            val sr = SpeechRecognizer.createSpeechRecognizer(this)
            sr.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}

                override fun onError(error: Int) {
                    val delay = when (error) {
                        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> 1400L
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> 5000L
                        else -> 650L
                    }
                    scheduleRestart(delay)
                }

                override fun onResults(results: Bundle?) {
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val heard = matches?.firstOrNull()?.trim().orEmpty()
                    if (heard.isNotEmpty() && matchesWakePhrase(heard)) {
                        MainActivity.deliverWakePhraseUtterance(heard)
                        scheduleRestart(1500L)
                    } else {
                        scheduleRestart(450L)
                    }
                }

                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 2)
            }
            speechRecognizer = sr
            sr.startListening(intent)
        } catch (_: Exception) {
            scheduleRestart(2000L)
        }
    }

    private fun matchesWakePhrase(heard: String): Boolean {
        val norm = heard.lowercase(Locale.getDefault())
            .replace(Regex("[^a-z0-9 ]+"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
        if (norm.contains(wakePhraseLower)) return true
        // Common phonetic approximations for "Koshira" on offline ASR
        if (wakePhraseLower.contains("koshira")) {
            return norm.contains("hey koshira") ||
                norm.contains("hey coshira") ||
                norm.contains("hey kashira") ||
                norm.contains("hey koshiro") ||
                norm.startsWith("koshira ")
        }
        return false
    }

    private fun destroyRecognizer() {
        try {
            speechRecognizer?.cancel()
            speechRecognizer?.destroy()
        } catch (_: Exception) {
        }
        speechRecognizer = null
    }

    private fun stopListeningInternal() {
        active = false
        isRunning = false
        mainHandler.removeCallbacksAndMessages(null)
        destroyRecognizer()
    }

    override fun onDestroy() {
        stopListeningInternal()
        super.onDestroy()
    }
}
