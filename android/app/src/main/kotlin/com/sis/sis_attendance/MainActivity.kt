package com.sis.sis_attendance

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Also rings for calls: the phone's own ringtone for one coming in, the "calling" tone for one going out. */
class MainActivity : FlutterFragmentActivity() {
    private var ringtone: Ringtone? = null
    private var tone: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sis/ring").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "ring" -> ring()
                    "ringback" -> ringback()
                    else -> quiet()
                }
                result.success(null)
            } catch (e: Exception) {
                result.error("ring", e.message, null)
            }
        }
    }

    private fun vibrator() = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator

    private fun ring() {
        quiet()
        val mode = (getSystemService(Context.AUDIO_SERVICE) as AudioManager).ringerMode
        // a silent phone stays silent, as for any other call
        if (mode == AudioManager.RINGER_MODE_NORMAL) {
            ringtone = RingtoneManager.getRingtone(applicationContext, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE))?.apply {
                audioAttributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
                if (Build.VERSION.SDK_INT >= 28) isLooping = true
                play()
            }
        }
        if (mode != AudioManager.RINGER_MODE_SILENT) {
            val pattern = longArrayOf(0, 1000, 1000)
            if (Build.VERSION.SDK_INT >= 26) vibrator().vibrate(VibrationEffect.createWaveform(pattern, 0))
            else @Suppress("DEPRECATION") vibrator().vibrate(pattern, 0)
        }
    }

    private fun ringback() {
        quiet()
        tone = ToneGenerator(AudioManager.STREAM_VOICE_CALL, 80).apply { startTone(ToneGenerator.TONE_SUP_RINGTONE) }
    }

    private fun quiet() {
        ringtone?.stop()
        ringtone = null
        tone?.stopTone()
        tone?.release()
        tone = null
        vibrator().cancel()
    }

    override fun onDestroy() {
        quiet()
        super.onDestroy()
    }
}
