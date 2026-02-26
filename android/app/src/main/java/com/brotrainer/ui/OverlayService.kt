package com.brotrainer.ui

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import com.brotrainer.R
import com.brotrainer.core.AppPrefs
import com.brotrainer.network.ApiClient
import java.util.concurrent.Executors

class OverlayService : Service() {
    private val api = ApiClient()
    private lateinit var appPrefs: AppPrefs
    private val networkExecutor = Executors.newSingleThreadExecutor()

    private var overlayView: View? = null
    private var windowManager: WindowManager? = null

    override fun onCreate() {
        super.onCreate()
        appPrefs = AppPrefs(this)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        startForeground(NOTIFICATION_ID, buildActionNotification())

        when (intent?.action) {
            ACTION_DONE -> {
                networkExecutor.execute {
                    api.markDone()
                    appPrefs.setSnoozedUntilEpochMillis(null)
                }
                shutdown()
            }
            ACTION_SNOOZE -> {
                val snoozeUntil = System.currentTimeMillis() + 15 * 60_000L
                networkExecutor.execute {
                    api.snooze(15)
                    appPrefs.setSnoozedUntilEpochMillis(snoozeUntil)
                }
                shutdown()
            }
            ACTION_DISMISS -> shutdown()
            ACTION_SHOW, null -> {
                if (Settings.canDrawOverlays(this)) {
                    showOverlay()
                }
            }
        }

        return START_NOT_STICKY
    }

    override fun onDestroy() {
        removeOverlay()
        networkExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun buildActionNotification() = NotificationCompat.Builder(this, CHANNEL_ID)
        .setContentTitle(getString(R.string.overlay_notification_title))
        .setContentText(getString(R.string.overlay_notification_text))
        .setSmallIcon(android.R.drawable.ic_dialog_alert)
        .setPriority(NotificationCompat.PRIORITY_HIGH)
        .addAction(0, getString(R.string.overlay_done), pendingIntentFor(ACTION_DONE))
        .addAction(0, getString(R.string.overlay_snooze), pendingIntentFor(ACTION_SNOOZE))
        .addAction(0, getString(R.string.overlay_dismiss), pendingIntentFor(ACTION_DISMISS))
        .setOngoing(true)
        .build()

    private fun pendingIntentFor(action: String): PendingIntent {
        val intent = Intent(this, OverlayService::class.java).apply { this.action = action }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getService(this, action.hashCode(), intent, flags)
    }

    private fun showOverlay() {
        if (overlayView != null) return

        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#DD101010"))
            setPadding(48, 64, 48, 64)
        }

        val title = TextView(this).apply {
            text = getString(R.string.overlay_title)
            textSize = 22f
            setTextColor(Color.WHITE)
        }

        val doneButton = Button(this).apply {
            text = getString(R.string.overlay_done)
            setOnClickListener { startService(Intent(this@OverlayService, OverlayService::class.java).apply { action = ACTION_DONE }) }
        }

        val snoozeButton = Button(this).apply {
            text = getString(R.string.overlay_snooze)
            setOnClickListener { startService(Intent(this@OverlayService, OverlayService::class.java).apply { action = ACTION_SNOOZE }) }
        }

        val dismissButton = Button(this).apply {
            text = getString(R.string.overlay_dismiss)
            setOnClickListener { startService(Intent(this@OverlayService, OverlayService::class.java).apply { action = ACTION_DISMISS }) }
        }

        root.addView(title)
        root.addView(doneButton)
        root.addView(snoozeButton)
        root.addView(dismissButton)

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP
        }

        windowManager?.addView(root, params)
        overlayView = root
    }

    private fun removeOverlay() {
        val root = overlayView ?: return
        windowManager?.removeView(root)
        overlayView = null
    }

    private fun shutdown() {
        removeOverlay()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Bro Trainer",
                NotificationManager.IMPORTANCE_HIGH,
            )
            manager.createNotificationChannel(channel)
        }
    }

    companion object {
        const val ACTION_SHOW = "com.brotrainer.action.SHOW"
        const val ACTION_DONE = "com.brotrainer.action.DONE"
        const val ACTION_SNOOZE = "com.brotrainer.action.SNOOZE"
        const val ACTION_DISMISS = "com.brotrainer.action.DISMISS"

        private const val CHANNEL_ID = "bro_trainer_overlay"
        private const val NOTIFICATION_ID = 1001
    }
}
