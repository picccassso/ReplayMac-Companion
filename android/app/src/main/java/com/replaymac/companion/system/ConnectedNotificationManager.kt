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
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch

/** Only the fields actually rendered in the persistent connected notification. */
internal data class ConnectedNotificationState(
    val serverName: String,
    val headline: String,
    val isMicrophoneMuted: Boolean
)

internal fun connectedNotificationStateFor(
    connectionState: ConnectionState,
    snapshot: CompanionStateSnapshot
): ConnectedNotificationState? {
    val connected = connectionState as? ConnectionState.Connected ?: return null
    return ConnectedNotificationState(
        serverName = connected.serverName,
        headline = HomeControlLabels.headline(snapshot),
        isMicrophoneMuted = snapshot.isMicrophoneMuted
    )
}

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

    private val openIntent: PendingIntent by lazy {
        PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private val savePendingIntent: PendingIntent by lazy {
        PendingIntent.getBroadcast(
            context,
            1,
            Intent(context, NotificationActionReceiver::class.java).apply {
                action = NotificationActionReceiver.ACTION_SAVE_REPLAY
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private val mutePendingIntent: PendingIntent by lazy {
        PendingIntent.getBroadcast(
            context,
            2,
            Intent(context, NotificationActionReceiver::class.java).apply {
                action = NotificationActionReceiver.ACTION_TOGGLE_MIC
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun start() {
        ensureChannel()
        scope.launch {
            combine(repository.connectionState, repository.snapshot, ::connectedNotificationStateFor)
                .distinctUntilChanged()
                .collect { state ->
                    if (state != null) {
                        updateNotification(state)
                    } else {
                        cancelNotification()
                    }
                }
        }
    }

    fun refresh() {
        val state = connectedNotificationStateFor(
            repository.connectionState.value,
            repository.snapshot.value
        )
        if (state != null) {
            updateNotification(state)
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

    private fun updateNotification(state: ConnectedNotificationState) {
        if (!hasPermission()) return

        val micActionTitle = if (state.isMicrophoneMuted) "Unmute Mic" else "Mute Mic"
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_qs_save_replay)
            .setContentTitle("Connected to ${state.serverName}")
            .setContentText(state.headline)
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
