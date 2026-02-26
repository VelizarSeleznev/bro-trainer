package com.brotrainer.monitor

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import com.brotrainer.R
import com.brotrainer.core.AppPrefs
import com.brotrainer.core.DistractionTracker
import com.brotrainer.core.MonitorDecision
import com.brotrainer.core.RuleConfig
import com.brotrainer.network.OverlaySyncClient
import com.brotrainer.ui.OverlayService

class ActivityMonitorService : Service() {
    private val distractors = setOf(
        "org.telegram.messenger",
        "com.google.android.youtube",
        "com.zhiliaoapp.musically",
        "com.instagram.android",
    )

    private val pollIntervalMillis = 10_000L
    private val tracker = DistractionTracker()
    private val handler = Handler(Looper.getMainLooper())

    private lateinit var detector: ForegroundAppDetector
    private lateinit var appPrefs: AppPrefs
    private lateinit var overlaySyncClient: OverlaySyncClient

    private var lastInterventionEpochMillis: Long? = null
    private var running = false

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (!running) return
            evaluateAndMaybeIntervene()
            handler.postDelayed(this, pollIntervalMillis)
        }
    }

    override fun onCreate() {
        super.onCreate()
        detector = ForegroundAppDetector(this)
        appPrefs = AppPrefs(this)
        overlaySyncClient = OverlaySyncClient(
            deviceId = appPrefs.getOrCreateDeviceId(),
            onOverlayTrigger = {
                val overlayIntent = Intent(this, OverlayService::class.java).apply {
                    action = OverlayService.ACTION_SHOW
                }
                startService(overlayIntent)
            },
        )
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureMonitorChannel()
        val notification = NotificationCompat.Builder(this, CHANNEL_MONITOR)
            .setContentTitle(getString(R.string.monitor_notification_title))
            .setContentText(getString(R.string.monitor_notification_text))
            .setSmallIcon(android.R.drawable.ic_popup_sync)
            .setOngoing(true)
            .build()
        startForeground(NOTIFICATION_ID_MONITOR, notification)

        running = true
        handler.removeCallbacks(pollRunnable)
        handler.post(pollRunnable)
        overlaySyncClient.start()
        return START_STICKY
    }

    override fun onDestroy() {
        running = false
        handler.removeCallbacks(pollRunnable)
        overlaySyncClient.stop()
        super.onDestroy()
    }

    private fun evaluateAndMaybeIntervene() {
        val now = System.currentTimeMillis()
        val packageName = detector.getCurrentForegroundPackage(now)
        val isDistracting = packageName != null && distractors.contains(packageName)
        tracker.recordSample(pollIntervalMillis, isDistracting)

        val shouldIntervene = MonitorDecision.shouldLaunchOverlay(
            config = RuleConfig(),
            distractingMinutes = tracker.distractingMinutes(),
            lastInterventionEpochMillis = lastInterventionEpochMillis,
            snoozedUntilEpochMillis = appPrefs.getSnoozedUntilEpochMillis(),
            nowEpochMillis = now,
        )

        if (shouldIntervene) {
            lastInterventionEpochMillis = now
            tracker.reset()
            val overlayIntent = Intent(this, OverlayService::class.java).apply {
                action = OverlayService.ACTION_SHOW
            }
            startService(overlayIntent)
        }
    }

    private fun ensureMonitorChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_MONITOR,
                "Bro Trainer Monitor",
                NotificationManager.IMPORTANCE_LOW,
            )
            manager.createNotificationChannel(channel)
        }
    }

    companion object {
        private const val CHANNEL_MONITOR = "bro_trainer_monitor"
        private const val NOTIFICATION_ID_MONITOR = 2001
    }
}
