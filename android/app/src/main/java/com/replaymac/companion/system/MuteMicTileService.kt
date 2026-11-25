package com.replaymac.companion.system

import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import com.replaymac.companion.CompanionApplication
import com.replaymac.companion.R
import com.replaymac.companion.data.model.CompanionActions
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.network.OneShotCommandSender
import com.replaymac.companion.data.network.OneShotResult
import com.replaymac.companion.data.repository.CompanionRepository
import com.replaymac.companion.data.repository.RememberedMacStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class MuteMicTileService : TileService() {
    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        val repo = (applicationContext as? CompanionApplication)?.repository
        val state = repo?.connectionState?.value
        val snapshot = repo?.snapshot?.value
        val hasMac = RememberedMacStore(
            getSharedPreferences(CompanionRepository.PREFS_NAME, MODE_PRIVATE)
        ).load() != null

        tile.icon = Icon.createWithResource(this, R.drawable.ic_qs_mute_mic)
        tile.label = "Mute Mic"
        tile.state = when {
            state is ConnectionState.Connected && snapshot?.isMicrophoneMuted == true -> Tile.STATE_ACTIVE
            state is ConnectionState.Connected || hasMac -> Tile.STATE_INACTIVE
            else -> Tile.STATE_UNAVAILABLE
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = when {
                state is ConnectionState.Connected && snapshot?.isMicrophoneMuted == true -> "Muted"
                state is ConnectionState.Connected -> "Mic On"
                hasMac -> "Toggle mic"
                else -> "Pair Mac"
            }
        }
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        val repo = (applicationContext as? CompanionApplication)?.repository
        serviceScope.launch {
            val result = OneShotCommandSender.sendAction(
                context = applicationContext,
                activeRepository = repo,
                actionName = CompanionActions.TOGGLE_MICROPHONE
            )
            qsTile?.let { updated ->
                val isConnected = repo?.connectionState?.value is ConnectionState.Connected
                val isMuted = repo?.snapshot?.value?.isMicrophoneMuted == true
                updated.state = if (isConnected && isMuted) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    updated.subtitle = when (result) {
                        is OneShotResult.Sent -> if (isConnected) (if (isMuted) "Muted" else "Mic On") else "Toggled"
                        OneShotResult.NotPaired -> "Pair Mac first"
                        OneShotResult.ApprovalRequired -> "Approve in app"
                        is OneShotResult.Failed -> "Mac offline"
                    }
                }
                updated.updateTile()
            }
        }
    }

    override fun onDestroy() {
        serviceScope.cancel()
        super.onDestroy()
    }
}
