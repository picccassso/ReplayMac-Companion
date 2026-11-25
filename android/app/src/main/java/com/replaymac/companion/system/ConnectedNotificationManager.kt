package com.replaymac.companion.system

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.replaymac.companion.MainActivity
import com.replaymac.companion.R
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.repository.CompanionRepository
import com.replaymac.companion.ui.screens.HomeControlLabels
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.launch

/**
 * Maintains a quiet persistent notification while connected to ReplayMac (when
 * POST_NOTIFICATIONS permission is granted on Android 13+), offering quick
 * Save Replay and Mute/Unmute Mic actions.
 */
class ConnectedNotificationManager(
    private val context: Context,
    private val repository: CompanionRepository
) {
    companion object {
        const val CHANNEL_ID = "replaymac_connected"
        const val NOTIFICATION_ID = 7375
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    fun start() {
        ensureChannel()
        scope.launch {
            combine(repository.connectionState, repository.snapshot) { conn, snap -> conn to snap }
                .collect { (conn, snap) ->
                    if (conn is ConnectionState.Connected) {
                        updateNotification(conn, snap)
                    } else {
                        cancelNotification()
                    }
                }
        }
    }

    fun refresh() {
        val conn = repository.connectionState.value
        if (conn is ConnectionState.Connected) {
            updateNotification(conn, repository.snapshot.value)
        } else {
            cancelNotification()
        }
    }

    private fun ensureChannel() {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Connected Mac Controls",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Quick controls while connected to ReplayMac"
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun hasPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun updateNotification(conn: ConnectionState.Connected, snapshot: CompanionStateSnapshot) {
        if (!hasPermission()) return

        val openIntent = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val savePendingIntent = PendingIntent.getBroadcast(
            context,
            1,
            Intent(context, NotificationActionReceiver::class.java).apply {
                action = NotificationActionReceiver.ACTION_SAVE_REPLAY
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val mutePendingIntent = PendingIntent.getBroadcast(
            context,
            2,
            Intent(context, NotificationActionReceiver::class.java).apply {
                action = NotificationActionReceiver.ACTION_TOGGLE_MIC
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val micActionTitle = if (snapshot.isMicrophoneMuted) "Unmute Mic" else "Mute Mic"
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_qs_save_replay)
            .setContentTitle("Connected to ${conn.serverName}")
            .setContentText(HomeControlLabels.headline(snapshot))
            .setOngoing(true)
            .setSilent(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openIntent)
            .addAction(R.drawable.ic_qs_save_replay, "Save Replay", savePendingIntent)
            .addAction(R.drawable.ic_qs_mute_mic, micActionTitle, mutePendingIntent)
            .build()

        runCatching {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
        }
    }

    private fun cancelNotification() {
        runCatching {
            NotificationManagerCompat.from(context).cancel(NOTIFICATION_ID)
        }
    }
}
