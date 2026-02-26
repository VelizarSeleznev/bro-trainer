package com.brotrainer.ui

import android.Manifest
import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import android.widget.Button
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import com.brotrainer.R
import com.brotrainer.core.AppPrefs
import com.brotrainer.monitor.ActivityMonitorService
import com.brotrainer.network.ApiClient
import java.util.concurrent.Executors

class MainActivity : AppCompatActivity() {
    private lateinit var statusText: TextView
    private lateinit var appPrefs: AppPrefs
    private val api = ApiClient()
    private val networkExecutor = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        statusText = findViewById(R.id.statusText)
        appPrefs = AppPrefs(this)

        findViewById<Button>(R.id.grantUsageButton).setOnClickListener {
            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
        }

        findViewById<Button>(R.id.grantOverlayButton).setOnClickListener {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                android.net.Uri.parse("package:$packageName"),
            )
            startActivity(intent)
        }

        findViewById<Button>(R.id.startMonitorButton).setOnClickListener {
            maybeRequestNotifications()
            val intent = Intent(this, ActivityMonitorService::class.java)
            startForegroundService(intent)
            statusText.setText(R.string.status_running)
        }

        findViewById<Button>(R.id.stopMonitorButton).setOnClickListener {
            stopService(Intent(this, ActivityMonitorService::class.java))
            statusText.setText(R.string.status_stopped)
        }

        findViewById<Button>(R.id.testOverlayButton).setOnClickListener {
            val deviceId = appPrefs.getOrCreateDeviceId()
            networkExecutor.execute {
                runCatching { api.broadcastTestOverlay(deviceId = deviceId) }
                    .onSuccess { code ->
                        runOnUiThread {
                            if (code in 200..299) {
                                statusText.setText(R.string.broadcast_ok)
                            } else {
                                statusText.text = getString(R.string.broadcast_failed, code)
                            }
                        }
                    }
                    .onFailure { error ->
                        Log.e("BroTrainer", "broadcast test failed", error)
                        val simple = error::class.java.simpleName.ifEmpty { "error" }
                        runOnUiThread {
                            statusText.text = getString(R.string.broadcast_failed_exception, simple)
                        }
                    }
            }
            val intent = Intent(this, OverlayService::class.java).apply {
                action = OverlayService.ACTION_SHOW
            }
            startService(intent)
        }

        updateStatusSummary()
    }

    override fun onResume() {
        super.onResume()
        updateStatusSummary()
    }

    override fun onDestroy() {
        networkExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun updateStatusSummary() {
        val usage = if (hasUsageStatsAccess()) "usage=ok" else "usage=missing"
        val overlay = if (Settings.canDrawOverlays(this)) "overlay=ok" else "overlay=missing"
        statusText.text = "$usage, $overlay"
    }

    private fun hasUsageStatsAccess(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = appOps.unsafeCheckOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            packageName,
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun maybeRequestNotifications() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 100)
        }
    }
}
