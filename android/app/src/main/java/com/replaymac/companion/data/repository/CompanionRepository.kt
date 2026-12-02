package com.replaymac.companion.data.repository

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import com.replaymac.companion.data.connection.AutoReconnector
import com.replaymac.companion.data.demo.DemoCompanionSession
import com.replaymac.companion.data.model.CompanionActions
import com.replaymac.companion.data.model.CompanionServerEvent
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.CompanionVolumeTargets
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.model.DiscoveredMac
import com.replaymac.companion.data.model.MacEndpoint
import com.replaymac.companion.data.model.RememberedMac
import com.replaymac.companion.data.network.CompanionLink
import com.replaymac.companion.data.network.CompanionMediaUrl
import com.replaymac.companion.data.network.CompanionWebSocketClient
import com.replaymac.companion.data.network.NsdDiscoveryManager
import com.replaymac.companion.data.network.QrPairingPayload
import com.replaymac.companion.ui.screens.HomeControl
import com.replaymac.companion.ui.theme.ThemePalette
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong

data class AudioLevelsState(
    val microphone: Float = 0f,
    val systemAudio: Float = 0f
)

data class ActionFeedbackState(
    val id: Long,
    val kind: String,
    val title: String,
    val message: String
)

sealed interface ClipMediaState {
    data object Idle : ClipMediaState
    data object Loading : ClipMediaState
    data class Ready(
        val url: String,
        val filename: String,
        val fileSize: Long?,
        val mimeType: String
    ) : ClipMediaState
    data class Error(val message: String) : ClipMediaState
}

class CompanionRepository(
    context: Context,
    // Supervised, so one failing job can't silently stop the state collectors.
    private val scope: CoroutineScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
) {
    companion object {
        private const val TAG = "CompanionRepository"
        const val PREFS_NAME = "replaymac_companion_prefs"
        const val KEY_DEVICE_ID = "device_id"
        private const val KEY_LAST_HOST = "last_host"
        private const val KEY_LAST_PORT = "last_port"
        private const val KEY_KEEP_AWAKE = "keep_awake"
        private const val KEY_HAS_SEEN_ONBOARDING = "has_seen_onboarding"
        /** Long enough that a quick app switch keeps the connection. */
        private const val BACKGROUND_DISCONNECT_DELAY_MS = 30_000L
    }

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    val deviceId: String = prefs.getString(KEY_DEVICE_ID, null) ?: run {
        val newId = UUID.randomUUID().toString()
        prefs.edit().putString(KEY_DEVICE_ID, newId).apply()
        newId
    }

    val formattedDeviceName: String = run {
        val manufacturer = Build.MANUFACTURER.orEmpty().replaceFirstChar { it.uppercase() }
        val model = Build.MODEL.orEmpty()
        if (model.startsWith(manufacturer, ignoreCase = true)) {
            model
        } else {
            "$manufacturer $model".trim().ifEmpty { "Android Device" }
        }
    }

    private val pairingSecrets = PairingSecretStore(
        context.getSharedPreferences(PairingSecretStore.PREFS_NAME, Context.MODE_PRIVATE)
    )

    private val nsdManager = NsdDiscoveryManager(context, scope)
    private val wsClient = CompanionWebSocketClient(
        deviceId = deviceId,
        secrets = pairingSecrets,
        deviceName = formattedDeviceName,
        scope = scope
    )

    /**
     * A pretend Mac with sample data, for trying the app without one. It never
     * opens a socket, and the remembered-Mac, pairing and last-host logic below
     * is wired to [wsClient] only, so the demo leaves all of that untouched.
     */
    private val demo = DemoCompanionSession(scope)

    /** Where commands go: the demo while it runs, otherwise the Mac's socket. */
    private val activeLink: CompanionLink
        get() = if (demo.isRunning) demo else wsClient

    val isDemoActive: StateFlow<Boolean> =
        demo.connectionState.map { it is ConnectionState.Connected }
            .stateIn(scope, SharingStarted.Eagerly, demo.isRunning)

    val discoveredMacs: StateFlow<List<DiscoveredMac>> = nsdManager.discoveredMacs
    val isDiscovering: StateFlow<Boolean> = nsdManager.isDiscovering
    private val rememberedMacStore = RememberedMacStore(prefs)
    private val deckStore = DeckCustomizationStore(prefs)

    private val _deckConfig = MutableStateFlow(deckStore.load())
    val deckConfig: StateFlow<DeckConfig> = _deckConfig.asStateFlow()

    private val _previouslyConnectedMacs = MutableStateFlow<List<RememberedMac>>(rememberedMacStore.loadAll())
    val previouslyConnectedMacs: StateFlow<List<RememberedMac>> = _previouslyConnectedMacs.asStateFlow()

    /** Starts out in the theme of the Mac the app will reconnect to. */
    private val themes = ThemeController(ThemeStore(prefs)).apply {
        showRemembered(rememberedMacStore.load())
    }

    /** The colours the UI draws with. */
    val themePalette: StateFlow<ThemePalette> = themes.palette
    /** "Match my Mac" in the Appearance sheet. */
    val matchMacTheme: StateFlow<Boolean> = themes.matchMac

    private val reconnector = AutoReconnector(
        scope = scope,
        connectionState = wsClient.connectionState,
        discoveredMacs = nsdManager.discoveredMacs,
        connect = ::openSocket,
        onPairingDenied = ::forgetAllMacs
    )

    /** Only look for the Mac while the app is on screen; it's cheap then and pointless otherwise. */
    @Volatile private var isForeground = false
    private var backgroundDisconnectJob: Job? = null

    /** Remaining candidate endpoints from a multi-host QR pairing scan. */
    @Volatile private var pendingQrCandidates: List<MacEndpoint> = emptyList()

    /**
     * The demo's Connected state while it runs. Otherwise the socket's, shown as
     * [ConnectionState.Reconnecting] while the remembered Mac is being found.
     */
    val connectionState: StateFlow<ConnectionState> =
        combine(wsClient.connectionState, reconnector.target, demo.connectionState) { state, target, demoState ->
            val settled = state is ConnectionState.Connected || state is ConnectionState.PendingApproval
            when {
                demoState is ConnectionState.Connected -> demoState
                target != null && !settled -> ConnectionState.Reconnecting(target.name)
                else -> state
            }
        }.stateIn(scope, SharingStarted.Eagerly, wsClient.connectionState.value)

    private val _snapshot = MutableStateFlow(CompanionStateSnapshot())
    val snapshot: StateFlow<CompanionStateSnapshot> = _snapshot.asStateFlow()

    private val _thumbnails = MutableStateFlow<Map<String, String>>(emptyMap())
    val thumbnails: StateFlow<Map<String, String>> = _thumbnails.asStateFlow()

    private val _audioLevels = MutableStateFlow(AudioLevelsState())
    val audioLevels: StateFlow<AudioLevelsState> = _audioLevels.asStateFlow()

    private val feedbackIdGenerator = AtomicLong(1L)
    private val _actionFeedback = MutableStateFlow<ActionFeedbackState?>(null)
    val actionFeedback: StateFlow<ActionFeedbackState?> = _actionFeedback.asStateFlow()

    private val _clipMediaStates = MutableStateFlow<Map<String, ClipMediaState>>(emptyMap())
    val clipMediaStates: StateFlow<Map<String, ClipMediaState>> = _clipMediaStates.asStateFlow()

    private val pendingThumbnailRequests = ConcurrentHashMap.newKeySet<String>()

    private val _keepScreenAwake = MutableStateFlow(prefs.getBoolean(KEY_KEEP_AWAKE, false))
    val keepScreenAwake: StateFlow<Boolean> = _keepScreenAwake.asStateFlow()

    private val _hasSeenOnboarding = MutableStateFlow(prefs.getBoolean(KEY_HAS_SEEN_ONBOARDING, false))
    val hasSeenOnboarding: StateFlow<Boolean> = _hasSeenOnboarding.asStateFlow()

    init {
        scope.launch {
            wsClient.events.collect { event ->
                handleServerEvent(event, fromDemo = false)
            }
        }
        scope.launch {
            // Events still queued when the demo stops must not refill the cleared state.
            demo.events.collect { event ->
                if (demo.isRunning) handleServerEvent(event, fromDemo = true)
            }
        }
        scope.launch {
            wsClient.connectionState.collect(::onSocketStateChanged)
        }
    }

    fun getLastConnectedHost(): String? = prefs.getString(KEY_LAST_HOST, null)
    fun getLastConnectedPort(): Int = prefs.getInt(KEY_LAST_PORT, CompanionWebSocketClient.DEFAULT_PORT)

    fun setKeepScreenAwake(enabled: Boolean) {
        _keepScreenAwake.value = enabled
        prefs.edit().putBoolean(KEY_KEEP_AWAKE, enabled).apply()
    }

    fun setMatchMacTheme(enabled: Boolean) {
        themes.setMatchMac(enabled)
    }

    fun setSystemDark(isDark: Boolean) {
        themes.setSystemDark(isDark)
    }

    /** Demo only: wears another atmosphere, which comes back through the demo's snapshots. */
    fun selectDemoAtmosphere(id: String) {
        if (demo.isRunning) demo.selectAtmosphere(id)
    }

    fun setHasSeenOnboarding(seen: Boolean) {
        _hasSeenOnboarding.value = seen
        prefs.edit().putBoolean(KEY_HAS_SEEN_ONBOARDING, seen).apply()
    }

    fun restartDiscovery() {
        nsdManager.restartDiscovery()
    }

    fun addManualTarget(name: String, host: String, port: Int) {
        nsdManager.addManualTarget(name, host, port)
    }

    /** A connection the user chose; it replaces any automatic reconnect in progress. */
    fun connect(host: String, port: Int = CompanionWebSocketClient.DEFAULT_PORT) {
        pendingQrCandidates = emptyList()
        reconnector.stop()
        openSocket(MacEndpoint(host, port))
    }

    /** Connects using candidates from a scanned QR code, trying remaining hosts if the first is unreachable. */
    fun connectFromQr(payload: QrPairingPayload) {
        reconnector.stop()
        val endpoints = payload.hosts.map { MacEndpoint(it, payload.port) }
        val first = endpoints.firstOrNull() ?: return
        pendingQrCandidates = endpoints.drop(1)
        openSocket(first)
    }

    /** Leaves the Mac, or the demo, for the Connect screen. */
    fun disconnect() {
        pendingQrCandidates = emptyList()
        demo.stop()
        reconnector.stop()
        wsClient.disconnect()
        clearMacState()
        themes.showRemembered(rememberedMacStore.load())
        updateDiscovery()
    }

    /** Swaps any Mac connection for the demo Mac, without touching the network. */
    fun startDemo() {
        pendingQrCandidates = emptyList()
        reconnector.stop()
        wsClient.disconnect()
        clearMacState()
        demo.start()
        updateDiscovery()
    }

    private fun clearMacState() {
        _snapshot.value = CompanionStateSnapshot()
        _thumbnails.value = emptyMap()
        _audioLevels.value = AudioLevelsState()
        _actionFeedback.value = null
        _clipMediaStates.value = emptyMap()
        pendingThumbnailRequests.clear()
    }

    fun clearError() {
        pendingQrCandidates = emptyList()
        wsClient.clearError()
    }

    fun dismissActionFeedback() {
        _actionFeedback.value = null
    }

    fun postLocalFeedback(kind: String, title: String, message: String) {
        _actionFeedback.value = ActionFeedbackState(
            id = feedbackIdGenerator.getAndIncrement(),
            kind = kind,
            title = title,
            message = message
        )
    }

    /**
     * The app came on screen: re-read the Mac's state if connected (it may have
     * changed while away), otherwise go and find the remembered Mac.
     */
    fun onAppForegrounded() {
        isForeground = true
        backgroundDisconnectJob?.cancel()
        if (demo.isRunning) {
            demo.resync()
            return
        }
        _previouslyConnectedMacs.value = rememberedMacStore.loadAll()
        when (wsClient.connectionState.value) {
            is ConnectionState.Connected -> wsClient.resync()
            is ConnectionState.Disconnected, is ConnectionState.Failed -> reconnectToRememberedMac()
            else -> {}
        }
        updateDiscovery()
    }

    /**
     * Stops looking for the Mac while off screen, and closes an open connection
     * after a grace period: the Mac's once-a-second telemetry would otherwise
     * keep waking the phone. Coming back reconnects to the remembered Mac.
     */
    fun onAppBackgrounded() {
        isForeground = false
        if (reconnector.target.value != null) {
            reconnector.stop()
            wsClient.disconnect()
        }
        updateDiscovery()
        backgroundDisconnectJob?.cancel()
        backgroundDisconnectJob = scope.launch {
            delay(BACKGROUND_DISCONNECT_DELAY_MS)
            // A socket still waiting for approval is kept, or the Mac's answer would be lost.
            if (!isForeground && wsClient.connectionState.value is ConnectionState.Connected) {
                wsClient.disconnect()
            }
        }
    }

    /** Discovery only serves the Connect screen and reconnects, so it runs only while one is on screen. */
    @Synchronized
    private fun updateDiscovery() {
        val needed = isForeground && !demo.isRunning && wsClient.connectionState.value !is ConnectionState.Connected
        if (needed) nsdManager.startDiscovery() else nsdManager.stopDiscovery()
    }

    fun forgetMac(mac: RememberedMac) {
        rememberedMacStore.remove(mac)
        mac.serverId?.let(pairingSecrets::remove)
        themes.forget(mac)
        _previouslyConnectedMacs.value = rememberedMacStore.loadAll()
        // On the Connect screen the app wears the remembered Mac's theme, which may just have changed.
        if (!demo.isRunning && wsClient.connectionState.value !is ConnectionState.Connected) {
            themes.showRemembered(rememberedMacStore.load())
        }
    }

    /** The Mac refused this phone: nothing about any Mac is worth keeping. */
    private fun forgetAllMacs() {
        rememberedMacStore.loadAll().forEach(themes::forget)
        rememberedMacStore.clear()
        _previouslyConnectedMacs.value = emptyList()
        if (!demo.isRunning) themes.showRemembered(null)
    }

    private fun reconnectToRememberedMac() {
        if (demo.isRunning) return
        val mac = rememberedMacStore.load() ?: return
        if (isForeground) reconnector.start(mac)
    }

    private fun onSocketStateChanged(state: ConnectionState) {
        when {
            state is ConnectionState.Connected -> {
                pendingQrCandidates = emptyList()
                rememberConnectedMac(state)
            }
            state is ConnectionState.PendingApproval -> {
                pendingQrCandidates = emptyList()
            }
            state is ConnectionState.Failed && state.pairingDenied -> {
                pendingQrCandidates = emptyList()
                forgetAllMacs()
            }
            state is ConnectionState.Failed && !state.wasConnected && pendingQrCandidates.isNotEmpty() -> {
                val next = pendingQrCandidates.first()
                pendingQrCandidates = pendingQrCandidates.drop(1)
                openSocket(next)
                return
            }
            state is ConnectionState.Failed && state.wasConnected -> {
                reconnectToRememberedMac()
            }
        }
        updateDiscovery()
    }

    private fun rememberConnectedMac(state: ConnectionState.Connected) {
        rememberedMacStore.save(
            RememberedMac.afterConnecting(
                previous = rememberedMacStore.load(),
                serverId = state.serverId,
                serverName = state.serverName,
                endpoint = MacEndpoint(state.host, state.port)
            )
        )
        _previouslyConnectedMacs.value = rememberedMacStore.loadAll()
    }

    private fun openSocket(endpoint: MacEndpoint) {
        // Prefill the manual form with the last network address, never the USB loopback.
        if (!endpoint.isUsb) {
            prefs.edit()
                .putString(KEY_LAST_HOST, endpoint.host)
                .putInt(KEY_LAST_PORT, endpoint.port)
                .apply()
        }
        _snapshot.value = CompanionStateSnapshot()
        wsClient.connect(endpoint.host, endpoint.port)
    }

    fun saveReplay() {
        activeLink.sendAction(CompanionActions.SAVE_REPLAY)
    }

    fun takeScreenshot() {
        activeLink.sendAction(CompanionActions.TAKE_SCREENSHOT)
    }

    fun saveReplayDuration(durationSeconds: Int) {
        activeLink.saveReplayDuration(durationSeconds)
    }

    fun saveExtendedReplay() {
        activeLink.sendAction(CompanionActions.SAVE_EXTENDED_REPLAY)
    }

    fun toggleBuffer() {
        activeLink.sendAction(CompanionActions.TOGGLE_BUFFER)
    }

    fun toggleSession() {
        activeLink.sendAction(CompanionActions.TOGGLE_SESSION)
    }

    fun toggleMicrophone() {
        activeLink.sendAction(CompanionActions.TOGGLE_MICROPHONE)
    }

    fun toggleSystemAudio() {
        activeLink.sendAction(CompanionActions.TOGGLE_SYSTEM_AUDIO)
    }

    fun toggleCamera() {
        activeLink.sendAction(CompanionActions.TOGGLE_CAMERA)
    }

    fun toggleCursor() {
        activeLink.sendAction(CompanionActions.TOGGLE_CURSOR)
    }

    fun toggleAutoRecordGames() {
        activeLink.sendAction(CompanionActions.TOGGLE_AUTO_RECORD_GAMES)
    }

    fun subscribeAudioLevels() {
        activeLink.subscribeAudioLevels()
    }

    fun unsubscribeAudioLevels() {
        activeLink.unsubscribeAudioLevels()
        _audioLevels.value = AudioLevelsState()
    }

    fun revealClip(clipId: String) {
        activeLink.revealClip(clipId)
    }

    fun deleteClip(clipId: String) {
        activeLink.deleteClip(clipId)
    }

    fun trimClip(clipId: String) {
        activeLink.trimClip(clipId)
    }

    fun copyClip(clipId: String) {
        activeLink.copyClip(clipId)
    }

    fun toggleClipFavorite(clipId: String) {
        activeLink.toggleClipFavorite(clipId)
    }

    fun updateClipMetadata(
        clipId: String,
        isFavorite: Boolean? = null,
        tags: List<String>? = null,
        note: String? = null
    ) {
        activeLink.updateClipMetadata(clipId, isFavorite, tags, note)
    }

    fun renameClip(clipId: String, newName: String) {
        activeLink.renameClip(clipId, newName)
    }

    fun requestClipMedia(clipId: String) {
        _clipMediaStates.update { it + (clipId to ClipMediaState.Loading) }
        if (!activeLink.requestClipMedia(clipId)) {
            _clipMediaStates.update {
                it + (clipId to ClipMediaState.Error("Not connected to ReplayMac."))
            }
        }
    }

    fun clearClipMediaState(clipId: String) {
        _clipMediaStates.update { it - clipId }
    }

    fun setMicrophoneVolume(volume: Double) {
        val maxGain = maxOf(1.0, _snapshot.value.microphoneGainMax)
        val clamped = volume.coerceIn(0.0, maxGain)
        _snapshot.update {
            it.copy(
                microphoneGain = clamped,
                microphoneVolume = clamped.coerceIn(0.0, 1.0)
            )
        }
        activeLink.setVolume(CompanionVolumeTargets.MICROPHONE, clamped)
    }

    fun setSystemAudioVolume(volume: Double) {
        val clamped = volume.coerceIn(0.0, 1.0)
        _snapshot.update { it.copy(systemAudioVolume = clamped) }
        activeLink.setVolume(CompanionVolumeTargets.SYSTEM_AUDIO, clamped)
    }

    fun toggleAppMute(bundleId: String) {
        activeLink.toggleAppMute(bundleId)
    }

    fun unmuteAllApps() {
        activeLink.unmuteAllApps()
    }

    fun selectDisplay(displayId: String) {
        activeLink.selectDisplay(displayId)
    }

    fun applyProfile(profileId: String) {
        activeLink.applyProfile(profileId)
    }

    fun setCameraLayout(position: String? = null, size: String? = null) {
        activeLink.setCameraLayout(position, size)
    }

    fun pushToMute(active: Boolean) {
        activeLink.pushToMute(active)
    }

    fun requestThumbnail(clipId: String) {
        if (!_thumbnails.value.containsKey(clipId) && pendingThumbnailRequests.add(clipId)) {
            activeLink.getThumbnail(clipId)
        }
    }

    // ==================== Deck customization ====================

    fun moveDeckTile(control: HomeControl, delta: Int) {
        _deckConfig.value = deckStore.moveTile(control, delta)
    }

    fun setDeckTileVisible(control: HomeControl, visible: Boolean) {
        _deckConfig.value = deckStore.setTileVisible(control, visible)
    }

    fun setDeckVolumeButtonSave(enabled: Boolean) {
        _deckConfig.value = deckStore.setVolumeButtonSave(enabled)
    }

    fun resetDeckConfig() {
        _deckConfig.value = deckStore.reset()
    }

    private fun handleServerEvent(event: CompanionServerEvent, fromDemo: Boolean) {
        when (event) {
            is CompanionServerEvent.Snapshot -> applySnapshot(event.snapshot, fromDemo)
            is CompanionServerEvent.StateChanged -> applySnapshot(event.snapshot, fromDemo)
            is CompanionServerEvent.Telemetry -> {
                _snapshot.update { current ->
                    if (current.hasVisibleTelemetryChange(event.tick)) {
                        current.applying(event.tick)
                    } else {
                        current
                    }
                }
            }
            is CompanionServerEvent.Thumbnail -> {
                pendingThumbnailRequests.remove(event.clipId)
                if (event.base64 != null) {
                    _thumbnails.update { current ->
                        current + (event.clipId to event.base64)
                    }
                }
            }
            is CompanionServerEvent.AudioLevels -> {
                _audioLevels.value = AudioLevelsState(
                    microphone = event.microphone.toFloat().coerceIn(0f, 1f),
                    systemAudio = event.systemAudio.toFloat().coerceIn(0f, 1f)
                )
            }
            is CompanionServerEvent.ActionFeedback -> {
                _actionFeedback.value = ActionFeedbackState(
                    id = feedbackIdGenerator.getAndIncrement(),
                    kind = event.kind,
                    title = event.title,
                    message = event.message
                )
            }
            is CompanionServerEvent.ClipMedia -> {
                val resp = event.response
                val connectedHost = (wsClient.connectionState.value as? ConnectionState.Connected)?.host
                val isScreenshot = _snapshot.value.recentClips.firstOrNull { it.id == resp.clipId }?.isScreenshot == true
                val nextState = when {
                    !resp.error.isNullOrBlank() -> ClipMediaState.Error(resp.error)
                    resp.httpPort <= 0 || resp.token.isNullOrBlank() || connectedHost.isNullOrBlank() ->
                        ClipMediaState.Error("Clip media unavailable.")
                    else -> ClipMediaState.Ready(
                        url = CompanionMediaUrl.build(connectedHost, resp.httpPort, resp.clipId, resp.token),
                        filename = resp.filename ?: if (isScreenshot) "screenshot.png" else "clip.mp4",
                        fileSize = resp.fileSize,
                        mimeType = resp.mimeType ?: if (isScreenshot) "image/png" else "video/mp4"
                    )
                }
                _clipMediaStates.update { it + (resp.clipId to nextState) }
            }
            else -> {}
        }
    }

    private fun applySnapshot(snapshot: CompanionStateSnapshot, fromDemo: Boolean) {
        _snapshot.value = snapshot
        if (fromDemo) {
            themes.onDemoSnapshot(snapshot.theme)
        } else {
            val mac = wsClient.connectionState.value as? ConnectionState.Connected
            themes.onMacSnapshot(snapshot.theme, mac?.let { ThemeStore.macKey(it.serverId, it.serverName) })
        }
        pruneThumbnails(snapshot)
        fetchMissingThumbnails(snapshot)
    }

    private fun pruneThumbnails(snapshot: CompanionStateSnapshot) {
        val activeIds = snapshot.recentClips.map { it.id }.toSet()
        _thumbnails.update { current ->
            current.filterKeys { activeIds.contains(it) }
        }
    }

    private fun fetchMissingThumbnails(snapshot: CompanionStateSnapshot) {
        for (clip in snapshot.recentClips) {
            if (clip.hasThumbnail && !_thumbnails.value.containsKey(clip.id) && pendingThumbnailRequests.add(clip.id)) {
                activeLink.getThumbnail(clip.id)
            }
        }
    }
}
