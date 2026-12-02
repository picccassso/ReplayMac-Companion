package com.replaymac.companion

import android.app.Application
import com.replaymac.companion.data.repository.CompanionRepository
import com.replaymac.companion.system.ConnectedNotificationManager

class CompanionApplication : Application() {
    lateinit var repository: CompanionRepository
        private set

    lateinit var notificationManager: ConnectedNotificationManager
        private set

    override fun onCreate() {
        super.onCreate()
        repository = CompanionRepository(this)
        notificationManager = ConnectedNotificationManager(this, repository).apply { start() }
    }
}
