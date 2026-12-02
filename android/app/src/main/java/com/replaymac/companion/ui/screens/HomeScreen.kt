package com.replaymac.companion.ui.screens

import android.content.res.Configuration
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.VolumeOff
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.Brush
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.DesktopMac
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.FiberManualRecord
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Lightbulb
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.MicOff
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PhotoCamera
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PowerSettingsNew
import androidx.compose.material.icons.rounded.SportsEsports
import androidx.compose.material.icons.rounded.Stop
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material.icons.rounded.Videocam
import androidx.compose.material.icons.rounded.VideocamOff
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.replaymac.companion.data.model.CompanionClipSummary
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.repository.ActionFeedbackState
import com.replaymac.companion.ui.components.AccentButton
import com.replaymac.companion.ui.components.ActionFeedbackToast
import com.replaymac.companion.ui.components.ActionTile
import com.replaymac.companion.ui.components.DemoModeBanner
import com.replaymac.companion.ui.components.DualProgressMeters
import com.replaymac.companion.ui.components.GlassBackground
import com.replaymac.companion.ui.components.GlassButton
import com.replaymac.companion.ui.components.GlassButtonGroup
import com.replaymac.companion.ui.components.GlassCard
import com.replaymac.companion.ui.components.GlassDialog
import com.replaymac.companion.ui.components.GroupIconButton
import com.replaymac.companion.ui.components.RecentClipItem
import com.replaymac.companion.ui.components.RowSeparator
import com.replaymac.companion.ui.components.SectionHeader
import com.replaymac.companion.ui.components.StatusDot
import com.replaymac.companion.ui.components.glass
import com.replaymac.companion.ui.components.glassPressable
import com.replaymac.companion.ui.components.safeContentPadding
import com.replaymac.companion.ui.theme.AppColors
import com.replaymac.companion.ui.theme.AppRadii
import com.replaymac.companion.ui.theme.AppTheme

@Composable
fun HomeScreen(
    connectionState: ConnectionState,
    snapshot: CompanionStateSnapshot,
    thumbnails: Map<String, String>,
    /** Shows the demo banner: the "Mac" is sample data and [onDisconnect] leaves the demo. */
    isDemo: Boolean = false,
    keepScreenAwake: Boolean,
    onToggleKeepScreenAwake: () -> Unit,
    onDisconnect: () -> Unit,
    onSaveReplay: () -> Unit,
    onTakeScreenshot: () -> Unit = {},
    onSaveReplayDuration: (Int) -> Unit = {},
    onSaveExtendedReplay: () -> Unit,
    onToggleBuffer: () -> Unit,
    onToggleSession: () -> Unit,
    onToggleMicrophone: () -> Unit,
    onToggleSystemAudio: () -> Unit,
    onToggleCamera: () -> Unit,
    onClipSelected: (CompanionClipSummary) -> Unit,
    onOpenTutorial: () -> Unit = {},
    onOpenAudioMixer: () -> Unit = {},
    onOpenCaptureSetup: () -> Unit = {},
    onOpenAppearance: () -> Unit = {},
    actionFeedback: ActionFeedbackState? = null,
    onDismissActionFeedback: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    val configuration = LocalConfiguration.current
    val isLandscape = configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
    val screenHeightDp = configuration.screenHeightDp
    val screenWidthDp = configuration.screenWidthDp
    val isCompactLandscape = isLandscape && (screenHeightDp < 500 || screenWidthDp < 960)
    val isCompact = if (isLandscape) isCompactLandscape else (screenWidthDp < 430)
    val serverName = (connectionState as? ConnectionState.Connected)?.serverName ?: "ReplayMac"
    val deviceName = (connectionState as? ConnectionState.Connected)?.deviceName
    var showQuickSaveDialog by remember { mutableStateOf(false) }

    val onControl: (HomeControl) -> Unit = { control ->
        when (control) {
            HomeControl.SaveReplay -> onSaveReplay()
            HomeControl.TakeScreenshot -> onTakeScreenshot()
            HomeControl.SaveExtendedReplay -> onSaveExtendedReplay()
            HomeControl.ReplayBuffer -> onToggleBuffer()
            HomeControl.Session -> onToggleSession()
            HomeControl.Microphone -> onToggleMicrophone()
            HomeControl.SystemAudio -> onToggleSystemAudio()
            HomeControl.Camera -> onToggleCamera()
        }
    }

    val horizontalMargin = if (isLandscape) 24.dp else 16.dp

    GlassBackground(modifier = modifier) {
        Column(Modifier.fillMaxSize()) {
            if (isDemo) {
                DemoModeBanner(
                    onExitDemo = onDisconnect,
                    modifier = Modifier
                        .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
                        .padding(start = horizontalMargin, end = horizontalMargin, top = 8.dp)
                )
            }
            LazyColumn(
                modifier = Modifier.fillMaxWidth().weight(1f),
                contentPadding = safeContentPadding(
                    horizontal = horizontalMargin,
                    top = if (isDemo) 12.dp else 8.dp,
                    bottom = 24.dp,
                    includeTopInset = !isDemo
                ),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                item {
                    HomeTopBar(
                        serverName = serverName,
                        deviceName = deviceName,
                        keepScreenAwake = keepScreenAwake,
                        onToggleKeepScreenAwake = onToggleKeepScreenAwake,
                        onOpenTutorial = onOpenTutorial,
                        onOpenAppearance = onOpenAppearance,
                        onDisconnect = onDisconnect
                    )
                }

                item {
                    if (isLandscape) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(16.dp),
                            verticalAlignment = Alignment.Top
                        ) {
                            StatusCard(
                                snapshot = snapshot,
                                onToggleBuffer = onToggleBuffer,
                                onOpenCaptureSetup = onOpenCaptureSetup,
                                modifier = Modifier.weight(if (isCompactLandscape) 0.88f else 1f)
                            )
                            Column(
                                modifier = Modifier.weight(if (isCompactLandscape) 1.12f else 1.5f),
                                verticalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                ControlGrid(
                                    snapshot = snapshot,
                                    columns = if (isCompactLandscape) 2 else 3,
                                    isCompact = isCompact,
                                    onControl = onControl,
                                    onOpenAudioMixer = onOpenAudioMixer,
                                    onOpenQuickSavePresets = { showQuickSaveDialog = true }
                                )
                                if (snapshot.isQuickSavePresetsAvailable) {
                                    QuickSavePresetRow(
                                        snapshot = snapshot,
                                        onSaveReplay = onSaveReplay,
                                        onSaveDuration = onSaveReplayDuration
                                    )
                                }
                            }
                        }
                    } else {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            StatusCard(
                                snapshot = snapshot,
                                onToggleBuffer = onToggleBuffer,
                                onOpenCaptureSetup = onOpenCaptureSetup
                            )
                            ControlGrid(
                                snapshot = snapshot,
                                columns = 2,
                                isCompact = isCompact,
                                onControl = onControl,
                                onOpenAudioMixer = onOpenAudioMixer,
                                onOpenQuickSavePresets = { showQuickSaveDialog = true }
                            )
                            if (snapshot.isQuickSavePresetsAvailable) {
                                QuickSavePresetRow(
                                    snapshot = snapshot,
                                    onSaveReplay = onSaveReplay,
                                    onSaveDuration = onSaveReplayDuration
                                )
                            }
                        }
                    }
                }

                item {
                    SessionClipsSection(
                        recentClips = snapshot.recentClips,
                        thumbnails = thumbnails,
                        onClipSelected = onClipSelected
                    )
                }
            }
        }

        ActionFeedbackToast(
            feedback = actionFeedback,
            onDismiss = onDismissActionFeedback,
            modifier = Modifier
                .align(Alignment.TopCenter)
                .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
                .padding(horizontal = horizontalMargin, vertical = 10.dp)
                .widthIn(max = 520.dp)
        )
    }

    if (showQuickSaveDialog) {
        QuickSavePresetsDialog(
            defaultDurationSeconds = snapshot.bufferDurationSeconds,
            canSave = snapshot.canSaveQuickReplay,
            onSelectDefault = {
                showQuickSaveDialog = false
                onSaveReplay()
            },
            onSelectDuration = { secs ->
                showQuickSaveDialog = false
                onSaveReplayDuration(secs)
            },
            onDismiss = { showQuickSaveDialog = false }
        )
    }
}

// ==================== Top bar ====================

internal fun formatConnectedStatus(deviceName: String?): String {
    return if (!deviceName.isNullOrBlank()) {
        "Connected • $deviceName"
    } else {
        "Connected"
    }
}

@Composable
private fun HomeTopBar(
    serverName: String,
    deviceName: String? = null,
    keepScreenAwake: Boolean,
    onToggleKeepScreenAwake: () -> Unit,
    onOpenTutorial: () -> Unit,
    onOpenAppearance: () -> Unit,
    onDisconnect: () -> Unit
) {
    val statusLabel = formatConnectedStatus(deviceName)

    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Column(modifier = Modifier.weight(1f).padding(start = 4.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = serverName,
                style = MaterialTheme.typography.headlineMedium,
                color = AppColors.TextPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(Modifier.size(6.dp).background(AppColors.Success, CircleShape))
                Text(statusLabel, style = MaterialTheme.typography.labelMedium, color = AppColors.TextSecondary)
            }
        }

        GlassButtonGroup {
            GroupIconButton(
                icon = Icons.Rounded.Brush,
                contentDescription = "Appearance",
                onClick = onOpenAppearance,
                tint = AppColors.TextSecondary
            )
            GroupIconButton(
                icon = Icons.Rounded.Lightbulb,
                contentDescription = if (keepScreenAwake) "Deck mode on, screen stays awake" else "Deck mode off",
                onClick = onToggleKeepScreenAwake,
                selected = keepScreenAwake,
                tint = AppColors.TextSecondary
            )
            GroupIconButton(
                icon = Icons.AutoMirrored.Rounded.HelpOutline,
                contentDescription = "Quick guide",
                onClick = onOpenTutorial,
                tint = AppColors.TextSecondary
            )
            GroupIconButton(
                icon = Icons.Rounded.PowerSettingsNew,
                contentDescription = "Disconnect",
                onClick = onDisconnect,
                tint = AppColors.Danger
            )
        }
    }
}

// ==================== Status ====================

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun StatusCard(
    snapshot: CompanionStateSnapshot,
    onToggleBuffer: () -> Unit,
    onOpenCaptureSetup: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    val setupPillLabel = HomeControlLabels.setupPillLabel(snapshot)
    val autoRecordLabel = HomeControlLabels.autoRecordStatusLabel(snapshot)

    GlassCard(modifier = modifier.fillMaxWidth()) {
        Column(modifier = Modifier.padding(18.dp).animateContentSize()) {
            Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(modifier = Modifier.padding(top = 4.dp)) {
                    StatusDot(isLive = snapshot.isRecording || snapshot.isSessionRecording)
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        text = HomeControlLabels.headline(snapshot),
                        style = MaterialTheme.typography.titleMedium,
                        color = AppColors.TextPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = HomeControlLabels.subheadline(snapshot),
                        style = MaterialTheme.typography.bodySmall,
                        color = AppColors.TextSecondary,
                        maxLines = 4,
                        overflow = TextOverflow.Ellipsis,
                        softWrap = true
                    )
                }
                BufferToggleButton(isRunning = snapshot.isRecording, onClick = onToggleBuffer)
            }

            if (autoRecordLabel != null) {
                Spacer(Modifier.height(10.dp))
                val isAutoRecordingActive = !snapshot.activeGameName.isNullOrBlank()
                Row(
                    modifier = Modifier
                        .glass(
                            CircleShape,
                            if (isAutoRecordingActive) AppColors.SuccessContainer else AppColors.SurfaceGlassSubtle
                        )
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.SportsEsports,
                        contentDescription = null,
                        tint = if (isAutoRecordingActive) AppColors.Success else AppColors.TextSecondary,
                        modifier = Modifier.size(14.dp)
                    )
                    Text(
                        text = autoRecordLabel,
                        style = MaterialTheme.typography.labelMedium,
                        color = if (isAutoRecordingActive) AppColors.Success else AppColors.TextSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }

            if (snapshot.warnings.isNotEmpty()) {
                Spacer(Modifier.height(10.dp))
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    snapshot.warnings.forEach { warning ->
                        Row(
                            modifier = Modifier
                                .glass(CircleShape, AppColors.Warning.copy(alpha = 0.16f))
                                .padding(horizontal = 11.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.WarningAmber,
                                contentDescription = "Warning",
                                tint = AppColors.Warning,
                                modifier = Modifier.size(14.dp)
                            )
                            Text(
                                text = warning,
                                style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Medium),
                                color = AppColors.Warning,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }
            }

            if (setupPillLabel != null) {
                Spacer(Modifier.height(14.dp))
                Row(
                    modifier = Modifier
                        .glassPressable(onClick = onOpenCaptureSetup, shape = CircleShape)
                        .glass(CircleShape, AppColors.SurfaceGlassSubtle)
                        .padding(horizontal = 12.dp, vertical = 7.dp)
                        .semantics { contentDescription = "Capture setup: $setupPillLabel" },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.DesktopMac,
                        contentDescription = null,
                        tint = AppTheme.palette.accent,
                        modifier = Modifier.size(14.dp)
                    )
                    Text(
                        text = setupPillLabel,
                        style = MaterialTheme.typography.labelMedium,
                        color = AppColors.TextPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false)
                    )
                    Icon(
                        imageVector = Icons.Rounded.ChevronRight,
                        contentDescription = null,
                        tint = AppColors.TextSecondary,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }

            AnimatedVisibility(
                visible = snapshot.isRecording,
                enter = fadeIn() + expandVertically(),
                exit = fadeOut() + shrinkVertically()
            ) {
                Column {
                    Spacer(Modifier.height(18.dp))
                    DualProgressMeters(
                        bufferedSeconds = snapshot.bufferedSeconds,
                        bufferDurationSeconds = snapshot.bufferDurationSeconds,
                        bufferMemoryFormatted = snapshot.bufferMemoryFormatted,
                        longBufferEnabled = snapshot.longBufferEnabled,
                        extendedBufferElapsedSeconds = snapshot.extendedBufferElapsedSeconds,
                        longBufferDurationSeconds = snapshot.longBufferDurationSeconds
                    )
                }
            }
        }
    }
}

/**
 * The desktop status card's buffer button: a red play circle that grows into
 * a "Stop Buffer" pill while the buffer runs.
 */
@Composable
private fun BufferToggleButton(isRunning: Boolean, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .height(40.dp)
            .glassPressable(onClick = onClick, shape = CircleShape)
            .background(AppColors.Danger.copy(alpha = 0.16f), CircleShape)
            .padding(horizontal = 11.dp)
            .semantics { contentDescription = if (isRunning) "Stop replay buffer" else "Start replay buffer" },
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(
            imageVector = if (isRunning) Icons.Rounded.Stop else Icons.Rounded.PlayArrow,
            contentDescription = null,
            tint = AppColors.Danger,
            modifier = Modifier.size(18.dp)
        )
        AnimatedVisibility(
            visible = isRunning,
            enter = fadeIn() + expandHorizontally(),
            exit = fadeOut() + shrinkHorizontally()
        ) {
            Text(
                text = "Stop Buffer",
                style = MaterialTheme.typography.labelLarge,
                color = AppColors.Danger,
                modifier = Modifier.padding(start = 6.dp, end = 3.dp)
            )
        }
    }
}

// ==================== Controls ====================

@Composable
private fun ControlGrid(
    snapshot: CompanionStateSnapshot,
    columns: Int,
    onControl: (HomeControl) -> Unit,
    modifier: Modifier = Modifier,
    onOpenAudioMixer: () -> Unit = {},
    onOpenQuickSavePresets: () -> Unit = {},
    isCompact: Boolean = false
) {
    val tiles = HomeControlLabels.tiles(snapshot)
    val spacing = if (isCompact) 10.dp else 12.dp
    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(spacing)) {
        tiles.chunked(columns).forEach { row ->
            // Intrinsic height keeps every tile in a row the same size, even
            // when one title wraps onto a second line.
            Row(
                modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Min),
                horizontalArrangement = Arrangement.spacedBy(spacing)
            ) {
                row.forEach { spec ->
                    val longClick = when {
                        spec.hasSecondaryAction -> onOpenAudioMixer
                        spec.control == HomeControl.SaveReplay && snapshot.isQuickSavePresetsAvailable -> onOpenQuickSavePresets
                        else -> null
                    }
                    ActionTile(
                        title = spec.title,
                        subtitle = spec.subtitle,
                        icon = iconFor(spec.control, snapshot),
                        onClick = { onControl(spec.control) },
                        tone = spec.tone,
                        isEnabled = spec.isEnabled,
                        isLoading = spec.isLoading,
                        isCompact = isCompact,
                        compactTitle = spec.compactTitle,
                        onSecondaryClick = if (spec.hasSecondaryAction) onOpenAudioMixer else null,
                        onLongClick = longClick,
                        modifier = Modifier.weight(1f).fillMaxHeight()
                    )
                }
                if (row.size > 1) repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun QuickSavePresetRow(
    snapshot: CompanionStateSnapshot,
    onSaveReplay: () -> Unit,
    onSaveDuration: (Int) -> Unit
) {
    val enabled = snapshot.canSaveQuickReplay
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            modifier = Modifier.padding(start = 2.dp)
        ) {
            Icon(
                imageVector = Icons.Rounded.Timer,
                contentDescription = null,
                tint = AppColors.TextTertiary,
                modifier = Modifier.size(14.dp)
            )
            Text(
                text = "Quick Save",
                style = MaterialTheme.typography.labelMedium,
                color = AppColors.TextSecondary
            )
        }
        Spacer(Modifier.weight(1f))
        QuickPresetChip(
            label = "15s",
            enabled = enabled,
            onClick = { onSaveDuration(15) }
        )
        QuickPresetChip(
            label = "60s",
            enabled = enabled,
            onClick = { onSaveDuration(60) }
        )
        QuickPresetChip(
            label = "Default (${snapshot.bufferDurationSeconds}s)",
            enabled = enabled,
            onClick = onSaveReplay
        )
    }
}

@Composable
private fun QuickPresetChip(
    label: String,
    enabled: Boolean,
    onClick: () -> Unit
) {
    Box(
        modifier = Modifier
            .glassPressable(onClick = onClick, enabled = enabled, shape = CircleShape)
            .glass(CircleShape, AppColors.SurfaceGlassSubtle)
            .padding(horizontal = 12.dp, vertical = 6.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
            color = AppColors.TextPrimary
        )
    }
}

@Composable
private fun QuickSavePresetsDialog(
    defaultDurationSeconds: Int,
    canSave: Boolean,
    onSelectDefault: () -> Unit,
    onSelectDuration: (Int) -> Unit,
    onDismiss: () -> Unit
) {
    GlassDialog(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .fillMaxWidth(0.86f)
                .widthIn(max = 380.dp)
                .glass(RoundedCornerShape(AppRadii.Large.dp), AppTheme.palette.surfaceElevated)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                text = "Quick-Save Replay",
                style = MaterialTheme.typography.titleLarge,
                color = AppColors.TextPrimary
            )
            Text(
                text = "Choose how far back to save from the buffer.",
                style = MaterialTheme.typography.bodySmall,
                color = AppColors.TextSecondary
            )
            AccentButton(
                text = "Save Last 15s",
                icon = Icons.Rounded.Download,
                enabled = canSave,
                onClick = { onSelectDuration(15) },
                modifier = Modifier.fillMaxWidth()
            )
            GlassButton(
                text = "Save Last 60s",
                icon = Icons.Rounded.History,
                enabled = canSave,
                onClick = { onSelectDuration(60) },
                modifier = Modifier.fillMaxWidth()
            )
            GlassButton(
                text = "Default (${defaultDurationSeconds}s)",
                enabled = canSave,
                onClick = onSelectDefault,
                modifier = Modifier.fillMaxWidth()
            )
            GlassButton(
                text = "Cancel",
                onClick = onDismiss,
                contentColor = AppColors.TextSecondary,
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}

/** Material equivalents of the desktop's SF Symbols for each action. */
internal fun iconFor(control: HomeControl, snapshot: CompanionStateSnapshot): ImageVector = when (control) {
    HomeControl.SaveReplay -> Icons.Rounded.Download
    HomeControl.TakeScreenshot -> Icons.Rounded.PhotoCamera
    HomeControl.SaveExtendedReplay -> Icons.Rounded.History
    HomeControl.ReplayBuffer -> if (snapshot.isRecording) Icons.Rounded.Pause else Icons.Rounded.PlayArrow
    HomeControl.Session -> if (snapshot.isSessionRecording) Icons.Rounded.Stop else Icons.Rounded.FiberManualRecord
    HomeControl.Microphone ->
        if (snapshot.isMicrophoneEnabled && !snapshot.isMicrophoneMuted) Icons.Rounded.Mic else Icons.Rounded.MicOff
    HomeControl.SystemAudio ->
        if (snapshot.isSystemAudioEnabled && !snapshot.isSystemAudioMuted) {
            Icons.AutoMirrored.Rounded.VolumeUp
        } else {
            Icons.AutoMirrored.Rounded.VolumeOff
        }
    HomeControl.Camera ->
        if (snapshot.isCameraOverlayEnabled) Icons.Rounded.Videocam else Icons.Rounded.VideocamOff
}

// ==================== Session history ====================

@Composable
private fun SessionClipsSection(
    recentClips: List<CompanionClipSummary>,
    thumbnails: Map<String, String>,
    onClipSelected: (CompanionClipSummary) -> Unit
) {
    Column(modifier = Modifier.fillMaxWidth().padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        SectionHeader(title = "This Session") {
            if (recentClips.isNotEmpty()) {
                Text(
                    text = "${recentClips.size} saved",
                    style = MaterialTheme.typography.labelMedium,
                    color = AppColors.TextSecondary
                )
            }
        }

        if (recentClips.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .glass(RoundedCornerShape(AppRadii.Medium.dp), AppColors.SurfaceGlassSubtle, rimAlpha = 0.6f)
                    .padding(16.dp)
            ) {
                Text(
                    text = "Clips and screenshots you save appear here until you quit ReplayMac.",
                    style = MaterialTheme.typography.bodySmall,
                    color = AppColors.TextSecondary
                )
            }
        } else {
            GlassCard(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(AppRadii.Medium.dp)) {
                Column(modifier = Modifier.fillMaxWidth()) {
                    recentClips.forEachIndexed { index, clip ->
                        RecentClipItem(
                            clip = clip,
                            thumbnailBase64 = thumbnails[clip.id],
                            onClick = { onClipSelected(clip) }
                        )
                        if (index < recentClips.lastIndex) RowSeparator(startIndent = 122.dp)
                    }
                }
            }
        }
    }
}
