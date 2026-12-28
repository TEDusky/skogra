package sk.skogsra.skogsra

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The end of a session, with the app open: a real vibration, as an
        // alarm's, not the light tick of touch feedback.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "skogsra/buzz")
            .setMethodCallHandler { call, result ->
                if (call.method == "buzz") {
                    val timings = call.argument<List<Int>>("timings").orEmpty()
                    buzz(timings.map { it.toLong() }.toLongArray())
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /** [timings]: off, on, off, on… in milliseconds. */
    private fun buzz(timings: LongArray) {
        if (timings.isEmpty()) return
        val vibrator = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager)
                .defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (!vibrator.hasVibrator()) return
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, -1)
            return
        }
        // Full strength on the "on" parts, where the phone can set it.
        val amplitudes = IntArray(timings.size) { if (it % 2 == 1) 255 else 0 }
        val effect = VibrationEffect.createWaveform(timings, amplitudes, -1)
        // As an alarm: it goes on when touch feedback is off.
        if (Build.VERSION.SDK_INT >= 33) {
            vibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(
                effect,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        }
    }
}
