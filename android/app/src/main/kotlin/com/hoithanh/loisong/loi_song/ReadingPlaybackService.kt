package com.hoithanh.loisong.loi_song

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder

class ReadingPlaybackService : Service() {
    companion object {
        const val CHANNEL_ID = "thien_thu_media_playback"
        const val NOTIFICATION_ID = 7712

        const val ACTION_UPDATE = "com.hoithanh.loisong.ACTION_UPDATE"
        const val ACTION_STOP_SERVICE = "com.hoithanh.loisong.ACTION_STOP_SERVICE"
        const val ACTION_MEDIA_PREV = "com.hoithanh.loisong.ACTION_MEDIA_PREV"
        const val ACTION_MEDIA_TOGGLE = "com.hoithanh.loisong.ACTION_MEDIA_TOGGLE"
        const val ACTION_MEDIA_NEXT = "com.hoithanh.loisong.ACTION_MEDIA_NEXT"
        const val ACTION_MEDIA_CLOSE = "com.hoithanh.loisong.ACTION_MEDIA_CLOSE"

        @Volatile
        var onMediaAction: ((String) -> Unit)? = null
    }

    private var mediaSession: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
        initMediaSession()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Nghe sách Thiên Thư",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Điều khiển nghe sách ngoài màn hình khoá và thanh trạng thái"
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            mgr.createNotificationChannel(channel)
        }
    }

    private fun initMediaSession() {
        val session = MediaSession(this, "ThienThuReadingSession")
        session.setCallback(object : MediaSession.Callback() {
            override fun onPlay() {
                onMediaAction?.invoke("play")
            }

            override fun onPause() {
                onMediaAction?.invoke("pause")
            }

            override fun onSkipToNext() {
                onMediaAction?.invoke("next")
            }

            override fun onSkipToPrevious() {
                onMediaAction?.invoke("prev")
            }

            override fun onStop() {
                onMediaAction?.invoke("stop")
                stopPlaybackForeground()
            }
        })
        session.isActive = true
        mediaSession = session
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_MEDIA_PREV -> onMediaAction?.invoke("prev")
            ACTION_MEDIA_TOGGLE -> onMediaAction?.invoke("toggle")
            ACTION_MEDIA_NEXT -> onMediaAction?.invoke("next")
            ACTION_MEDIA_CLOSE -> {
                onMediaAction?.invoke("stop")
                stopPlaybackForeground()
            }
            ACTION_STOP_SERVICE -> stopPlaybackForeground()
            ACTION_UPDATE -> updateSessionAndNotification(intent)
        }
        return START_NOT_STICKY
    }

    private fun updateSessionAndNotification(intent: Intent) {
        val bookTitle = intent.getStringExtra("bookTitle")?.ifBlank { "Thiên Thư" } ?: "Thiên Thư"
        val chapterTitle = intent.getStringExtra("chapterTitle")?.ifBlank { bookTitle } ?: bookTitle
        val author = intent.getStringExtra("author") ?: ""
        val voiceName = intent.getStringExtra("voiceName")?.ifBlank { "Thục Đoan" } ?: "Thục Đoan"
        val isPlaying = intent.getBooleanExtra("isPlaying", false)
        val speed = intent.getFloatExtra("speed", 1.0f)
        val paragraphIndex = intent.getIntExtra("paragraphIndex", 0).coerceAtLeast(0)
        val totalParagraphs = intent.getIntExtra("totalParagraphs", 1).coerceAtLeast(1)
        val activeParagraph = intent.getStringExtra("activeParagraph") ?: ""

        val session = mediaSession ?: return
        session.isActive = true

        val durationMs = totalParagraphs * 1000L
        val positionMs = (paragraphIndex * 1000L).coerceIn(0L, durationMs)

        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, chapterTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, "$bookTitle · Giọng $voiceName")
            .putString(MediaMetadata.METADATA_KEY_ALBUM, author.ifBlank { "Thiên Thư" })
            .putLong(MediaMetadata.METADATA_KEY_DURATION, durationMs)
            .build()
        session.setMetadata(metadata)

        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_SKIP_TO_NEXT or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_STOP

        val playbackState = PlaybackState.Builder()
            .setActions(actions)
            .setState(
                if (isPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                positionMs,
                if (isPlaying) speed else 0f
            )
            .build()
        session.setPlaybackState(playbackState)

        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPending = PendingIntent.getActivity(
            this,
            0,
            launchIntent ?: Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val prevAction = Notification.Action.Builder(
            android.R.drawable.ic_media_previous,
            "Đoạn trước",
            servicePendingIntent(ACTION_MEDIA_PREV, 1)
        ).build()

        val toggleAction = Notification.Action.Builder(
            if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
            if (isPlaying) "Tạm dừng" else "Phát",
            servicePendingIntent(ACTION_MEDIA_TOGGLE, 2)
        ).build()

        val nextAction = Notification.Action.Builder(
            android.R.drawable.ic_media_next,
            "Đoạn tiếp",
            servicePendingIntent(ACTION_MEDIA_NEXT, 3)
        ).build()

        val closeAction = Notification.Action.Builder(
            android.R.drawable.ic_menu_close_clear_cancel,
            "Đóng",
            servicePendingIntent(ACTION_MEDIA_CLOSE, 4)
        ).build()

        val subtitle = "$bookTitle · Giọng $voiceName (${paragraphIndex + 1}/$totalParagraphs)"
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(chapterTitle)
            .setContentText(activeParagraph.ifBlank { subtitle })
            .setSubText(subtitle)
            .setContentIntent(contentPending)
            .setDeleteIntent(servicePendingIntent(ACTION_MEDIA_CLOSE, 5))
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_TRANSPORT)
            .addAction(prevAction)
            .addAction(toggleAction)
            .addAction(nextAction)
            .addAction(closeAction)
            .setStyle(
                Notification.MediaStyle()
                    .setMediaSession(session.sessionToken)
                    .setShowActionsInCompactView(0, 1, 2)
            )
            .build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (_: Exception) {
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            mgr.notify(NOTIFICATION_ID, notification)
        }
    }

    private fun servicePendingIntent(action: String, requestCode: Int): PendingIntent {
        val i = Intent(this, ReadingPlaybackService::class.java).apply {
            this.action = action
        }
        return PendingIntent.getService(
            this,
            requestCode,
            i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun stopPlaybackForeground() {
        try {
            mediaSession?.isActive = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        try {
            mediaSession?.release()
            mediaSession = null
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
