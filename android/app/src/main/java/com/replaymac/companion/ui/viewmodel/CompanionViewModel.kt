package com.replaymac.companion.ui.viewmodel

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.replaymac.companion.data.model.CompanionClipSummary
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.model.DiscoveredMac
import com.replaymac.companion.data.model.MacEndpoint
import com.replaymac.companion.data.model.PreviouslyConnectedItem
import com.replaymac.companion.data.model.RememberedMac
import com.replaymac.companion.data.network.CompanionWebSocketClient
import com.replaymac.companion.data.network.QrPairingPayload
import com.replaymac.companion.data.repository.ActionFeedbackState
import com.replaymac.companion.data.repository.AudioLevelsState
import com.replaymac.companion.data.repository.ClipMediaState
import com.replaymac.companion.data.repository.CompanionRepository
import com.replaymac.companion.data.repository.DeckConfig
import com.replaymac.companion.ui.screens.HomeControl
import com.replaymac.companion.ui.theme.ThemePalette
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn

typealias PreviouslyConnectedItem = PreviouslyConnectedItem

class CompanionViewModel(
    private val repository: CompanionRepository
) : ViewModel() {

    val connectionState: StateFlow<ConnectionState> = repository.connectionState
    val snapshot: StateFlow<CompanionStateSnapshot> = repository.snapshot
    val thumbnails: StateFlow<Map<String, String>> = repository.thumbnails
    val audioLevels: StateFlow<AudioLevelsState> = repository.audioLevels
    val actionFeedback: StateFlow<ActionFeedbackState?> = repository.actionFeedback
    val clipMediaStates: StateFlow<Map<String, ClipMediaState>> = repository.clipMediaStates
    val deckConfig: StateFlow<DeckConfig> = repository.deckConfig
    val discoveredMacs: StateFlow<List<DiscoveredMac>> = repository.discoveredMacs
    val isDiscovering: StateFlow<Boolean> = repository.isDiscovering
    val keepScreenAwake: StateFlow<Boolean> = repository.keepScreenAwake
    val hasSeenOnboarding: StateFlow<Boolean> = repository.hasSeenOnboarding
    val previouslyConnectedMacs: StateFlow<List<RememberedMac>> = repository.previouslyConnectedMacs
    /** True while the app shows the demo Mac's sample data instead of a real Mac. */
    val isDemo: StateFlow<Boolean> = repository.isDemoActive
    /** The colours the whole app is drawn with, following the Mac unless "Match my Mac" is off. */
    val themePalette: StateFlow<ThemePalette> = repository.themePalette
    val matchMacTheme: StateFlow<Boolean> = repository.matchMacTheme

    val previouslyConnectedItems: StateFlow<List<PreviouslyConnectedItem>> =
        combine(repository.previouslyConnectedMacs, repository.discoveredMacs) { saved, discovered ->
            saved.map { mac ->
                val match = discovered.firstOrNull { mac.isSameMacAs(it) }
                val onlineEndpoint = match?.let { MacEndpoint(it.host, it.port) }
                PreviouslyConnectedItem(
                    mac = mac,
                    isOnline = match != null,
                    onlineEndpoint = onlineEndpoint
                )
            }
        }.stateIn(
            viewModelScope,
            SharingStarted.Eagerly,
            repository.previouslyConnectedMacs.value.map { mac ->
                val match = repository.discoveredMacs.value.firstOrNull { mac.isSameMacAs(it) }
                val onlineEndpoint = match?.let { MacEndpoint(it.host, it.port) }
                PreviouslyConnectedItem(
                    mac = mac,
                    isOnline = match != null,
                    onlineEndpoint = onlineEndpoint
                )
            }
        )

    val filteredDiscoveredMacs: StateFlow<List<DiscoveredMac>> =
        combine(repository.discoveredMacs, repository.previouslyConnectedMacs) { discovered, saved ->
            discovered.filter { d -> saved.none { it.isSameMacAs(d) } }
        }.stateIn(
            viewModelScope,
            SharingStarted.Eagerly,
            repository.discoveredMacs.value.filter { d -> repository.previouslyConnectedMacs.value.none { it.isSameMacAs(d) } }
        )

    private val _showTutorialDialog = MutableStateFlow(!repository.hasSeenOnboarding.value)
    val showTutorialDialog: StateFlow<Boolean> = _showTutorialDialog.asStateFlow()

    private val _selectedClipId = MutableStateFlow<String?>(null)
    val selectedClip: StateFlow<CompanionClipSummary?> =
        combine(_selectedClipId, repository.snapshot) { id, snap ->
            id?.let { clipId -> snap.recentClips.firstOrNull { it.id == clipId } }
        }.stateIn(viewModelScope, SharingStarted.Eagerly, null)

    private val _showAudioMixerSheet = MutableStateFlow(false)
    val showAudioMixerSheet: StateFlow<Boolean> = _showAudioMixerSheet.asStateFlow()

    private val _showCaptureSetupSheet = MutableStateFlow(false)
    val showCaptureSetupSheet: StateFlow<Boolean> = _showCaptureSetupSheet.asStateFlow()

    private val _showAppearanceSheet = MutableStateFlow(false)
    val showAppearanceSheet: StateFlow<Boolean> = _showAppearanceSheet.asStateFlow()

    private val _showQrScanner = MutableStateFlow(false)
    val showQrScanner: StateFlow<Boolean> = _showQrScanner.asStateFlow()

    private val _manualHost = MutableStateFlow(repository.getLastConnectedHost() ?: "")
    val manualHost: StateFlow<String> = _manualHost.asStateFlow()

    private val _manualPort = MutableStateFlow(repository.getLastConnectedPort().toString())
    val manualPort: StateFlow<String> = _manualPort.asStateFlow()

    fun openTutorial() {
        _showTutorialDialog.value = true
    }

    fun dismissTutorial() {
        _showTutorialDialog.value = false
        repository.setHasSeenOnboarding(true)
    }

    fun openAudioMixer() {
        _showAudioMixerSheet.value = true
    }

    fun dismissAudioMixer() {
        _showAudioMixerSheet.value = false
    }

    fun openCaptureSetup() {
        _showCaptureSetupSheet.value = true
    }

    fun dismissCaptureSetup() {
        _showCaptureSetupSheet.value = false
    }

    fun openAppearance() {
        _showAppearanceSheet.value = true
    }

    fun dismissAppearance() {
        _showAppearanceSheet.value = false
    }

    fun openQrScanner() {
        _showQrScanner.value = true
    }

    fun dismissQrScanner() {
        _showQrScanner.value = false
    }

    fun setMatchMacTheme(enabled: Boolean) {
        repository.setMatchMacTheme(enabled)
    }

    fun setSystemDark(isDark: Boolean) {
        repository.setSystemDark(isDark)
    }

    fun selectDemoAtmosphere(id: String) {
        repository.selectDemoAtmosphere(id)
    }

    fun setManualHost(host: String) {
        _manualHost.value = host
    }

    fun setManualPort(port: String) {
        _manualPort.value = port
    }

    fun dismissError() {
        repository.clearError()
    }

    fun dismissActionFeedback() {
        repository.dismissActionFeedback()
    }

    fun postLocalFeedback(kind: String, title: String, message: String) {
        repository.postLocalFeedback(kind, title, message)
    }

    /** Called when the app comes on screen: refreshes the Mac's state, or reconnects to it. */
    fun onAppForegrounded() {
        repository.onAppForegrounded()
    }

    fun onAppBackgrounded() {
        repository.onAppBackgrounded()
    }

    fun refreshDiscovery() {
        repository.clearError()
        repository.restartDiscovery()
    }

    fun connect(host: String, portStr: String) {
        val port = portStr.trim().toIntOrNull()?.takeIf { it in 1..65535 } ?: CompanionWebSocketClient.DEFAULT_PORT
        val trimmedHost = host.trim()
        _manualHost.value = trimmedHost
        _manualPort.value = port.toString()
        repository.connect(trimmedHost, port)
    }

    fun connectFromQr(payload: QrPairingPayload) {
        _showQrScanner.value = false
        payload.hosts.firstOrNull()?.let { _manualHost.value = it }
        _manualPort.value = payload.port.toString()
        repository.connectFromQr(payload)
    }

    /** Tries every control against a pretend Mac; leaving goes through [disconnect]. */
    fun startDemo() {
        repository.startDemo()
    }

    fun resolvedUsbPort(): Int =
        _manualPort.value.trim().toIntOrNull()?.takeIf { it in 1..65535 } ?: CompanionWebSocketClient.DEFAULT_PORT

    fun connectAdbUsb() {
        val port = resolvedUsbPort()
        _manualHost.value = "127.0.0.1"
        _manualPort.value = port.toString()
        repository.connect("127.0.0.1", port)
    }

    fun connectRememberedMac(item: PreviouslyConnectedItem) {
        val endpoint = item.onlineEndpoint ?: item.mac.networkEndpoint
        if (endpoint != null) {
            connect(endpoint.host, endpoint.port.toString())
        } else if (item.mac.usbPort != null) {
            connect("127.0.0.1", item.mac.usbPort.toString())
        }
    }

    fun forgetMac(mac: RememberedMac) {
        repository.forgetMac(mac)
    }

    fun disconnect() {
        _selectedClipId.value = null
        _showAudioMixerSheet.value = false
        _showCaptureSetupSheet.value = false
        _showAppearanceSheet.value = false
        repository.disconnect()
    }

    fun saveReplay() {
        repository.saveReplay()
    }

    fun saveReplayDuration(durationSeconds: Int) {
        repository.saveReplayDuration(durationSeconds)
    }

    fun saveExtendedReplay() {
        repository.saveExtendedReplay()
    }

    fun toggleBuffer() {
        repository.toggleBuffer()
    }

    fun toggleSession() {
        repository.toggleSession()
    }

    fun toggleMicrophone() {
        repository.toggleMicrophone()
    }

    fun toggleSystemAudio() {
        repository.toggleSystemAudio()
    }

    fun toggleCamera() {
        repository.toggleCamera()
    }

    fun toggleCursor() {
        repository.toggleCursor()
    }

    fun toggleAutoRecordGames() {
        repository.toggleAutoRecordGames()
    }

    fun subscribeAudioLevels() {
        repository.subscribeAudioLevels()
    }

    fun unsubscribeAudioLevels() {
        repository.unsubscribeAudioLevels()
    }

    fun selectClip(clip: CompanionClipSummary?) {
        _selectedClipId.value = clip?.id
        if (clip != null) {
            repository.requestThumbnail(clip.id)
        }
    }

    fun revealClip(clipId: String) {
        repository.revealClip(clipId)
    }

    fun deleteClip(clipId: String) {
        repository.deleteClip(clipId)
        _selectedClipId.value = null
    }

    fun trimClip(clipId: String) {
        repository.trimClip(clipId)
    }

    fun copyClip(clipId: String) {
        repository.copyClip(clipId)
    }

    fun toggleClipFavorite(clipId: String) {
        repository.toggleClipFavorite(clipId)
    }

    fun updateClipMetadata(
        clipId: String,
        isFavorite: Boolean? = null,
        tags: List<String>? = null,
        note: String? = null
    ) {
        repository.updateClipMetadata(clipId, isFavorite, tags, note)
    }

    fun renameClip(clipId: String, newName: String) {
        repository.renameClip(clipId, newName)
    }

    fun requestClipMedia(clipId: String) {
        repository.requestClipMedia(clipId)
    }

    fun clearClipMediaState(clipId: String) {
        repository.clearClipMediaState(clipId)
    }

    fun setMicrophoneVolume(volume: Double) {
        repository.setMicrophoneVolume(volume)
    }

    fun setSystemAudioVolume(volume: Double) {
        repository.setSystemAudioVolume(volume)
    }

    fun toggleAppMute(bundleId: String) {
        repository.toggleAppMute(bundleId)
    }

    fun unmuteAllApps() {
        repository.unmuteAllApps()
    }

    fun selectDisplay(displayId: String) {
        repository.selectDisplay(displayId)
    }

    fun applyProfile(profileId: String) {
        repository.applyProfile(profileId)
    }

    fun setCameraLayout(position: String? = null, size: String? = null) {
        repository.setCameraLayout(position, size)
    }

    fun pushToMute(active: Boolean) {
        repository.pushToMute(active)
    }

    fun setKeepScreenAwake(enabled: Boolean) {
        repository.setKeepScreenAwake(enabled)
    }

    fun moveDeckTile(control: HomeControl, delta: Int) {
        repository.moveDeckTile(control, delta)
    }

    fun setDeckTileVisible(control: HomeControl, visible: Boolean) {
        repository.setDeckTileVisible(control, visible)
    }

    fun setDeckOledAutoDim(enabled: Boolean) {
        repository.setDeckOledAutoDim(enabled)
    }

    fun setDeckVolumeButtonSave(enabled: Boolean) {
        repository.setDeckVolumeButtonSave(enabled)
    }

    fun resetDeckConfig() {
        repository.resetDeckConfig()
    }
}

class CompanionViewModelFactory(
    private val repository: CompanionRepository
) : ViewModelProvider.Factory {
    @Suppress("UNCHECKED_CAST")
    override fun <T : ViewModel> create(modelClass: Class<T>): T {
        if (modelClass.isAssignableFrom(CompanionViewModel::class.java)) {
            return CompanionViewModel(repository) as T
        }
        throw IllegalArgumentException("Unknown ViewModel class: ${modelClass.name}")
    }
}
