package com.replaymac.companion

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.network.QrPairingParser
import com.replaymac.companion.data.repository.ClipMediaState
import com.replaymac.companion.ui.components.CompanionHaptics
import com.replaymac.companion.ui.components.OnboardingDialog
import com.replaymac.companion.ui.screens.AppearanceBottomSheet
import com.replaymac.companion.ui.screens.AudioMixerBottomSheet
import com.replaymac.companion.ui.screens.CaptureSetupBottomSheet
import com.replaymac.companion.ui.screens.ClipDetailsBottomSheet
import com.replaymac.companion.ui.screens.ConnectionScreen
import com.replaymac.companion.ui.screens.DeckModeScreen
import com.replaymac.companion.ui.screens.HomeScreen
import com.replaymac.companion.ui.screens.QrScannerDialog
import com.replaymac.companion.ui.theme.AppTheme
import com.replaymac.companion.ui.theme.ReplayMacCompanionTheme
import com.replaymac.companion.ui.viewmodel.CompanionViewModel
import com.replaymac.companion.ui.viewmodel.CompanionViewModelFactory

class MainActivity : ComponentActivity() {

    companion object {
        const val ACTION_SAVE_REPLAY = "com.replaymac.companion.ACTION_SAVE_REPLAY"
        const val ACTION_TAKE_SCREENSHOT = "com.replaymac.companion.ACTION_TAKE_SCREENSHOT"
        const val ACTION_CONNECT = "com.replaymac.companion.ACTION_CONNECT"
        private const val KEY_ASKED_NOTIF_PERMISSION = "asked_post_notifications_v1"
    }

    private val viewModel: CompanionViewModel by viewModels {
        CompanionViewModelFactory((application as CompanionApplication).repository)
    }

    private var pendingShortcutSaveReplay by mutableStateOf(false)
    private var pendingShortcutTakeScreenshot by mutableStateOf(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(Color.TRANSPARENT)
        )
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent)

        setContent {
            val isSystemDark = isSystemInDarkTheme()
            LaunchedEffect(isSystemDark) {
                viewModel.setSystemDark(isSystemDark)
            }

            val palette by viewModel.themePalette.collectAsState()
            ReplayMacCompanionTheme(palette = palette) {
                val keepScreenAwake by viewModel.keepScreenAwake.collectAsState()
                val canvas = AppTheme.palette.canvas
                val isLightTheme = AppTheme.palette.isLight
                val view = LocalView.current

                SideEffect {
                    window.decorView.setBackgroundColor(canvas.toArgb())
                    val controller = WindowCompat.getInsetsController(window, view)
                    controller.isAppearanceLightStatusBars = isLightTheme
                    controller.isAppearanceLightNavigationBars = isLightTheme
                }

                LaunchedEffect(keepScreenAwake) {
                    if (keepScreenAwake) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }

                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = AppTheme.palette.canvas
                ) {
                    CompanionAppContent(
                        viewModel = viewModel,
                        pendingSaveReplay = pendingShortcutSaveReplay,
                        onConsumedPendingSaveReplay = { pendingShortcutSaveReplay = false },
                        pendingTakeScreenshot = pendingShortcutTakeScreenshot,
                        onConsumedPendingTakeScreenshot = { pendingShortcutTakeScreenshot = false }
                    )
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        intent ?: return
        when (intent.action) {
            ACTION_SAVE_REPLAY -> {
                if (viewModel.connectionState.value is ConnectionState.Connected) {
                    viewModel.saveReplay()
                } else {
                    pendingShortcutSaveReplay = true
                }
            }
            ACTION_TAKE_SCREENSHOT -> {
                if (viewModel.connectionState.value is ConnectionState.Connected) {
                    viewModel.takeScreenshot()
                } else {
                    pendingShortcutTakeScreenshot = true
                }
            }
            Intent.ACTION_VIEW -> {
                val dataStr = intent.dataString
                val payload = QrPairingParser.parse(dataStr)
                if (payload != null) {
                    viewModel.connectFromQr(payload)
                }
            }
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val isConnected = viewModel.connectionState.value is ConnectionState.Connected
        val isDeckMode = viewModel.keepScreenAwake.value
        val volumeSaveEnabled = viewModel.deckConfig.value.volumeButtonSaveEnabled
        if (isConnected && isDeckMode && volumeSaveEnabled &&
            (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP || event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                viewModel.saveReplay()
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onStart() {
        super.onStart()
        viewModel.onAppForegrounded()
    }

    override fun onStop() {
        viewModel.onAppBackgrounded()
        super.onStop()
    }

    internal fun shouldAskNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val prefs = getSharedPreferences("replaymac_companion_prefs", MODE_PRIVATE)
        if (prefs.getBoolean(KEY_ASKED_NOTIF_PERMISSION, false)) return false
        prefs.edit().putBoolean(KEY_ASKED_NOTIF_PERMISSION, true).apply()
        return true
    }
}

@Composable
fun CompanionAppContent(
    viewModel: CompanionViewModel,
    pendingSaveReplay: Boolean = false,
    onConsumedPendingSaveReplay: () -> Unit = {},
    pendingTakeScreenshot: Boolean = false,
    onConsumedPendingTakeScreenshot: () -> Unit = {}
) {
    val context = LocalContext.current
    val connectionState by viewModel.connectionState.collectAsState()
    val snapshot by viewModel.snapshot.collectAsState()
    val thumbnails by viewModel.thumbnails.collectAsState()
    val audioLevels by viewModel.audioLevels.collectAsState()
    val actionFeedback by viewModel.actionFeedback.collectAsState()
    val clipMediaStates by viewModel.clipMediaStates.collectAsState()
    val deckConfig by viewModel.deckConfig.collectAsState()
    val filteredDiscoveredMacs by viewModel.filteredDiscoveredMacs.collectAsState()
    val previouslyConnectedItems by viewModel.previouslyConnectedItems.collectAsState()
    val isDiscovering by viewModel.isDiscovering.collectAsState()
    val keepScreenAwake by viewModel.keepScreenAwake.collectAsState()
    val selectedClip by viewModel.selectedClip.collectAsState()
    val showAudioMixerSheet by viewModel.showAudioMixerSheet.collectAsState()
    val showCaptureSetupSheet by viewModel.showCaptureSetupSheet.collectAsState()
    val manualHost by viewModel.manualHost.collectAsState()
    val manualPort by viewModel.manualPort.collectAsState()
    val showTutorialDialog by viewModel.showTutorialDialog.collectAsState()
    val isDemo by viewModel.isDemo.collectAsState()
    val showAppearanceSheet by viewModel.showAppearanceSheet.collectAsState()
    val showQrScanner by viewModel.showQrScanner.collectAsState()
    val matchMacTheme by viewModel.matchMacTheme.collectAsState()

    val notifPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) {
            (context.applicationContext as? CompanionApplication)?.notificationManager?.refresh()
        }
    }

    LaunchedEffect(connectionState, pendingSaveReplay, pendingTakeScreenshot) {
        if (connectionState is ConnectionState.Connected) {
            if (pendingSaveReplay) {
                viewModel.saveReplay()
                onConsumedPendingSaveReplay()
            }
            if (pendingTakeScreenshot) {
                viewModel.takeScreenshot()
                onConsumedPendingTakeScreenshot()
            }
            val activity = context as? MainActivity
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                activity?.shouldAskNotificationPermission() == true
            ) {
                notifPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
        }
    }

    val view = LocalView.current
    var previousSaveStatus by remember { mutableStateOf(snapshot.saveStatus) }
    LaunchedEffect(snapshot.saveStatus) {
        val outcome = CompanionHaptics.saveTransitionOutcome(previousSaveStatus, snapshot.saveStatus)
        previousSaveStatus = snapshot.saveStatus
        if (outcome != null) {
            CompanionHaptics.performOutcome(view, outcome)
        }
    }

    val anySheetOpen = selectedClip != null || showAudioMixerSheet || showCaptureSetupSheet ||
        showAppearanceSheet || showTutorialDialog || showQrScanner
    BackHandler(enabled = connectionState is ConnectionState.Connected && keepScreenAwake && !anySheetOpen) {
        viewModel.setKeepScreenAwake(false)
    }

    if (connectionState is ConnectionState.Connected) {
        if (keepScreenAwake) {
            DeckModeScreen(
                connectionState = connectionState,
                snapshot = snapshot,
                deckConfig = deckConfig,
                actionFeedback = actionFeedback,
                onDismissActionFeedback = { viewModel.dismissActionFeedback() },
                onExitDeckMode = { viewModel.setKeepScreenAwake(false) },
                onSaveReplay = { viewModel.saveReplay() },
                onTakeScreenshot = { viewModel.takeScreenshot() },
                onSaveReplayDuration = { secs -> viewModel.saveReplayDuration(secs) },
                onSaveExtendedReplay = { viewModel.saveExtendedReplay() },
                onToggleBuffer = { viewModel.toggleBuffer() },
                onToggleSession = { viewModel.toggleSession() },
                onToggleMicrophone = { viewModel.toggleMicrophone() },
                onToggleSystemAudio = { viewModel.toggleSystemAudio() },
                onToggleCamera = { viewModel.toggleCamera() },
                onOpenAudioMixer = { viewModel.openAudioMixer() },
                onPushToMute = { active -> viewModel.pushToMute(active) },
                onMoveDeckTile = { ctrl, delta -> viewModel.moveDeckTile(ctrl, delta) },
                onSetDeckTileVisible = { ctrl, vis -> viewModel.setDeckTileVisible(ctrl, vis) },
                onSetDeckVolumeButtonSave = { enabled -> viewModel.setDeckVolumeButtonSave(enabled) },
                onResetDeckConfig = { viewModel.resetDeckConfig() }
            )
        } else {
            HomeScreen(
                connectionState = connectionState,
                snapshot = snapshot,
                thumbnails = thumbnails,
                isDemo = isDemo,
                keepScreenAwake = keepScreenAwake,
                onToggleKeepScreenAwake = { viewModel.setKeepScreenAwake(true) },
                onDisconnect = { viewModel.disconnect() },
                onSaveReplay = { viewModel.saveReplay() },
                onTakeScreenshot = { viewModel.takeScreenshot() },
                onSaveReplayDuration = { secs -> viewModel.saveReplayDuration(secs) },
                onSaveExtendedReplay = { viewModel.saveExtendedReplay() },
                onToggleBuffer = { viewModel.toggleBuffer() },
                onToggleSession = { viewModel.toggleSession() },
                onToggleMicrophone = { viewModel.toggleMicrophone() },
                onToggleSystemAudio = { viewModel.toggleSystemAudio() },
                onToggleCamera = { viewModel.toggleCamera() },
                onClipSelected = { clip -> viewModel.selectClip(clip) },
                onOpenTutorial = { viewModel.openTutorial() },
                onOpenAudioMixer = { viewModel.openAudioMixer() },
                onOpenCaptureSetup = { viewModel.openCaptureSetup() },
                onOpenAppearance = { viewModel.openAppearance() },
                actionFeedback = actionFeedback,
                onDismissActionFeedback = { viewModel.dismissActionFeedback() }
            )
        }
    } else {
        ConnectionScreen(
            connectionState = connectionState,
            discoveredMacs = filteredDiscoveredMacs,
            previouslyConnectedItems = previouslyConnectedItems,
            isDiscovering = isDiscovering,
            manualHost = manualHost,
            manualPort = manualPort,
            onManualHostChange = { viewModel.setManualHost(it) },
            onManualPortChange = { viewModel.setManualPort(it) },
            onConnect = { host, port -> viewModel.connect(host, port) },
            onConnectRemembered = { item -> viewModel.connectRememberedMac(item) },
            onForgetMac = { mac -> viewModel.forgetMac(mac) },
            onConnectAdbUsb = { viewModel.connectAdbUsb() },
            onRefreshDiscovery = { viewModel.refreshDiscovery() },
            onCancelConnection = { viewModel.disconnect() },
            onDismissError = { viewModel.dismissError() },
            onOpenTutorial = { viewModel.openTutorial() },
            onOpenQrScanner = { viewModel.openQrScanner() },
            onTryDemo = { viewModel.startDemo() }
        )
    }

    if (showQrScanner) {
        QrScannerDialog(
            onQrScanned = { payload -> viewModel.connectFromQr(payload) },
            onDismiss = { viewModel.dismissQrScanner() }
        )
    }

    if (showTutorialDialog) {
        OnboardingDialog(
            onDismiss = { viewModel.dismissTutorial() }
        )
    }

    selectedClip?.let { clip ->
        ClipDetailsBottomSheet(
            clip = clip,
            thumbnailBase64 = thumbnails[clip.id],
            isDemo = isDemo,
            mediaState = clipMediaStates[clip.id] ?: ClipMediaState.Idle,
            onRequestClipMedia = { clipId -> viewModel.requestClipMedia(clipId) },
            onClearClipMedia = { clipId -> viewModel.clearClipMediaState(clipId) },
            onPostFeedback = { kind, title, msg -> viewModel.postLocalFeedback(kind, title, msg) },
            onToggleFavorite = { clipId -> viewModel.toggleClipFavorite(clipId) },
            onUpdateMetadata = { clipId, fav, tags, note -> viewModel.updateClipMetadata(clipId, fav, tags, note) },
            onRenameClip = { clipId, newName -> viewModel.renameClip(clipId, newName) },
            onRevealInFinder = { clipId -> viewModel.revealClip(clipId) },
            onDeleteClip = { clipId -> viewModel.deleteClip(clipId) },
            onTrimClip = { clipId -> viewModel.trimClip(clipId) },
            onCopyClip = { clipId -> viewModel.copyClip(clipId) },
            onDismiss = { viewModel.selectClip(null) }
        )
    }

    if (showAudioMixerSheet && connectionState is ConnectionState.Connected) {
        AudioMixerBottomSheet(
            snapshot = snapshot,
            audioLevels = audioLevels,
            onSubscribeAudioLevels = { viewModel.subscribeAudioLevels() },
            onUnsubscribeAudioLevels = { viewModel.unsubscribeAudioLevels() },
            onToggleMicrophone = { viewModel.toggleMicrophone() },
            onToggleSystemAudio = { viewModel.toggleSystemAudio() },
            onMicrophoneVolumeChange = { volume -> viewModel.setMicrophoneVolume(volume) },
            onSystemAudioVolumeChange = { volume -> viewModel.setSystemAudioVolume(volume) },
            onToggleAppMute = { bundleId -> viewModel.toggleAppMute(bundleId) },
            onUnmuteAllApps = { viewModel.unmuteAllApps() },
            onDismiss = { viewModel.dismissAudioMixer() }
        )
    }

    if (showAppearanceSheet && connectionState is ConnectionState.Connected) {
        AppearanceBottomSheet(
            macTheme = snapshot.theme,
            matchMac = matchMacTheme,
            isDemo = isDemo,
            onMatchMacChange = { enabled -> viewModel.setMatchMacTheme(enabled) },
            onSelectDemoAtmosphere = { id -> viewModel.selectDemoAtmosphere(id) },
            onDismiss = { viewModel.dismissAppearance() }
        )
    }

    if (showCaptureSetupSheet && connectionState is ConnectionState.Connected) {
        CaptureSetupBottomSheet(
            snapshot = snapshot,
            onSelectDisplay = { displayId -> viewModel.selectDisplay(displayId) },
            onApplyProfile = { profileId -> viewModel.applyProfile(profileId) },
            onToggleCursor = { viewModel.toggleCursor() },
            onToggleAutoRecordGames = { viewModel.toggleAutoRecordGames() },
            onSetCameraLayout = { pos, size -> viewModel.setCameraLayout(pos, size) },
            onDismiss = { viewModel.dismissCaptureSetup() }
        )
    }
}
