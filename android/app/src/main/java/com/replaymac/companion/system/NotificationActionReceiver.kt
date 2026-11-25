package com.replaymac.companion.system

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.replaymac.companion.CompanionApplication

class NotificationActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_SAVE_REPLAY = "com.replaymac.companion.NOTIFICATION_SAVE_REPLAY"
        const val ACTION_TOGGLE_MIC = "com.replaymac.companion.NOTIFICATION_TOGGLE_MIC"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val repo = (context.applicationContext as? CompanionApplication)?.repository ?: return
        when (intent.action) {
            ACTION_SAVE_REPLAY -> repo.saveReplay()
            ACTION_TOGGLE_MIC -> repo.toggleMicrophone()
        }
    }
}
