package com.example.subway

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // lib/data/stay_awake.dart: 여정 중 화면이 꺼져도 위치 확인이 이어지게 한다.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dochak/awake")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hold" -> {
                        holdAwake()
                        result.success(null)
                    }
                    "release" -> {
                        releaseAwake()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // lib/data/alarm.dart: 하차 알람의 진동과 소리가 나갈 곳을 정한다.
        alarmChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dochak/alarm")
        alarmChannel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "begin" -> {
                        endAlarm()
                        val route = when {
                            headphones() -> "earphones"
                            audio.ringerMode != AudioManager.RINGER_MODE_NORMAL -> "none"
                            else -> "speaker"
                        }
                        if (call.argument<Boolean>("vibrate") == true) vibrate()
                        if (route == "earphones") watchUnplug()
                        result.success(route)
                    }
                    "end" -> {
                        endAlarm()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private val audio by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }

    @Suppress("DEPRECATION")
    private val vibrator by lazy { getSystemService(Context.VIBRATOR_SERVICE) as Vibrator }

    private fun headphones(): Boolean {
        val types = mutableSetOf(
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
        )
        if (Build.VERSION.SDK_INT >= 26) types += AudioDeviceInfo.TYPE_USB_HEADSET
        if (Build.VERSION.SDK_INT >= 31) types += AudioDeviceInfo.TYPE_BLE_HEADSET
        return audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any { it.type in types }
    }

    private fun vibrate() {
        val pattern = longArrayOf(0, 600, 300, 600, 900)
        if (Build.VERSION.SDK_INT >= 33) {
            vibrator.vibrate(
                VibrationEffect.createWaveform(pattern, 0),
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
        } else if (Build.VERSION.SDK_INT >= 26) {
            @Suppress("DEPRECATION")
            vibrator.vibrate(
                VibrationEffect.createWaveform(pattern, 0),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(pattern, 0)
        }
    }

    private lateinit var alarmChannel: MethodChannel
    private var unplugReceiver: BroadcastReceiver? = null

    /** 이어폰이 빠져 소리가 스피커로 나가려는 순간을 앱에 알린다. */
    private fun watchUnplug() {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                alarmChannel.invokeMethod("unplugged", null)
            }
        }
        unplugReceiver = receiver
        // 시스템만 보내는 방송이라 공개 여부와 상관없이 받는다.
        registerReceiver(receiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
    }

    private fun endAlarm() {
        unplugReceiver?.let { unregisterReceiver(it) }
        unplugReceiver = null
        vibrator.cancel()
    }

    private fun holdAwake() {
        if (wakeLock?.isHeld == true) return
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "dochak:journey").apply {
            setReferenceCounted(false)
            // 끄는 걸 놓쳐도 배터리를 계속 쓰지 않게 3시간 뒤에는 저절로 풀린다.
            acquire(3 * 60 * 60 * 1000L)
        }
    }

    private fun releaseAwake() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    override fun onDestroy() {
        releaseAwake()
        endAlarm()
        super.onDestroy()
    }
}
