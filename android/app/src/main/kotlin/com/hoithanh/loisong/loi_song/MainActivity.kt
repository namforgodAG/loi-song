package com.hoithanh.loisong.loi_song

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "vn.hoithanh.loi_song/live_activity"
        private const val REQ_POST_NOTIFICATIONS = 8821
    }

    private var liveActivityChannel: MethodChannel? = null
    private var askedNotificationPermission = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        )
        liveActivityChannel = channel

        ReadingPlaybackService.onMediaAction = { action ->
            runOnUiThread {
                try {
                    liveActivityChannel?.invokeMethod("onMediaAction", action)
                } catch (_: Exception) {
                }
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateNowPlaying" -> {
                    ensureNotificationPermissionIfNeeded()
                    val args = call.arguments as? Map<*, *>
                    if (args != null) {
                        val serviceIntent = Intent(this, ReadingPlaybackService::class.java).apply {
                            action = ReadingPlaybackService.ACTION_UPDATE
                            putExtra("bookTitle", args["bookTitle"]?.toString() ?: "Thiên Thư")
                            putExtra("author", args["author"]?.toString() ?: "")
                            putExtra("chapterTitle", args["chapterTitle"]?.toString() ?: "")
                            putExtra("voiceName", args["voiceName"]?.toString() ?: "Thục Đoan")
                            putExtra("isPlaying", (args["isPlaying"] as? Boolean) ?: false)
                            putExtra("speed", ((args["speed"] as? Number)?.toFloat()) ?: 1.0f)
                            putExtra("paragraphIndex", ((args["paragraphIndex"] as? Number)?.toInt()) ?: 0)
                            putExtra("totalParagraphs", ((args["totalParagraphs"] as? Number)?.toInt()) ?: 1)
                            putExtra("activeParagraph", args["activeParagraph"]?.toString() ?: "")
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(serviceIntent)
                            } else {
                                startService(serviceIntent)
                            }
                        } catch (_: Exception) {
                            try {
                                startService(serviceIntent)
                            } catch (_: Exception) {
                            }
                        }
                    }
                    result.success(null)
                }
                "stopNowPlaying" -> {
                    try {
                        val stopIntent = Intent(this, ReadingPlaybackService::class.java).apply {
                            action = ReadingPlaybackService.ACTION_STOP_SERVICE
                        }
                        startService(stopIntent)
                    } catch (_: Exception) {
                    }
                    result.success(null)
                }
                "getAppStorageDir" -> {
                    result.success(filesDir.absolutePath)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ensureNotificationPermissionIfNeeded() {
        if (askedNotificationPermission) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                askedNotificationPermission = true
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_POST_NOTIFICATIONS
                )
            }
        }
    }

    override fun onDestroy() {
        ReadingPlaybackService.onMediaAction = null
        liveActivityChannel = null
        super.onDestroy()
    }
}
