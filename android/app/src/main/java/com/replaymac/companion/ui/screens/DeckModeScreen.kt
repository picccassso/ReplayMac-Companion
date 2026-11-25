package com.replaymac.companion.ui.screens

import android.content.res.Configuration
import android.os.SystemClock
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowDownward
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.MicOff
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.repository.ActionFeedbackState
import com.replaymac.companion.data.repository.DeckConfig
import com.replaymac.companion.ui.components.ActionFeedbackToast
import com.replaymac.companion.ui.components.ActionTile
import com.replaymac.companion.ui.components.CompanionHaptics
import com.replaymac.companion.ui.components.GlassBackground
import com.replaymac.companion.ui.components.GlassButton
import com.replaymac.companion.ui.components.GlassCard
import com.replaymac.companion.ui.components.GlassDialog
import com.replaymac.companion.ui.components.GlassIconButton
import com.replaymac.companion.ui.components.RowSeparator
import com.replaymac.companion.ui.components.StatusDot
import com.replaymac.companion.ui.components.glass
import com.replaymac.companion.ui.components.glassPressable
import com.replaymac.companion.ui.components.safeContentPadding
import com.replaymac.companion.ui.theme.AppColors
import com.replaymac.companion.ui.theme.AppRadii
import com.replaymac.companion.ui.theme.AppTheme
import kotlinx.coroutines.delay

private const val DECK_OLED_DIM_TIMEOUT_MS = 30_000L

@Composable
fun DeckModeScreen(
    connectionState: ConnectionState,
    snapshot: CompanionStateSnapshot,
    deckConfig: DeckConfig,
    actionFeedback: ActionFeedbackState?,
    onDismissActionFeedback: () -> Unit,
    onExitDeckMode: () -> Unit,
    onSaveReplay: () -> Unit,
    onSaveReplayDuration: (Int) -> Unit,
    onSaveExtendedReplay: () -> Unit,
    onToggleBuffer: () -> Unit,
    onToggleSession: () -> Unit,
    onToggleMicrophone: () -> Unit,
    onToggleSystemAudio: () -> Unit,
    onToggleCamera: () -> Unit,
    onOpenAudioMixer: () -> Unit,
    onPushToMute: (Boolean) -> Unit,
    onMoveDeckTile: (HomeControl, Int) -> Unit,
    onSetDeckTileVisible: (HomeControl, Boolean) -> Unit,
    onSetDeckOledAutoDim: (Boolean) -> Unit,
    onSetDeckVolumeButtonSave: (Boolean) -> Unit,
    onResetDeckConfig: () -> Unit
) {
    val configuration = LocalConfiguration.current
    val isLandscape = configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
    val serverName = (connectionState as? ConnectionState.Connected)?.serverName ?: "ReplayMac"
    var showCustomizeDialog by remember { mutableStateOf(false) }

    var lastInteractionMs by remember { mutableLongStateOf(SystemClock.elapsedRealtime()) }
    var isOledDimmed by remember { mutableStateOf(false) }

    LaunchedEffect(deckConfig.oledAutoDimEnabled, lastInteractionMs) {
        if (!deckConfig.oledAutoDimEnabled) {
            isOledDimmed = false
        } else {
            isOledDimmed = false
            delay(DECK_OLED_DIM_TIMEOUT_MS)
            isOledDimmed = true
        }
    }

    val dimAlpha by animateFloatAsState(
        targetValue = if (isOledDimmed) 0.88f else 0f,
        animationSpec = tween(600),
        label = "oledDim"
    )

    val availableSpecs = remember(snapshot) {
        HomeControlLabels.tiles(snapshot).associateBy { it.control }
    }
    val orderedVisibleSpecs = remember(deckConfig, availableSpecs) {
        deckConfig.orderedVisibleControls(availableSpecs.keys).mapNotNull { availableSpecs[it] }
    }

    val onControl: (HomeControl) -> Unit = { control ->
        when (control) {
            HomeControl.SaveReplay -> onSaveReplay()
            HomeControl.SaveExtendedReplay -> onSaveExtendedReplay()
            HomeControl.ReplayBuffer -> onToggleBuffer()
            HomeControl.Session -> onToggleSession()
            HomeControl.Microphone -> onToggleMicrophone()
            HomeControl.SystemAudio -> onToggleSystemAudio()
            HomeControl.Camera -> onToggleCamera()
        }
    }

    GlassBackground(
        modifier = Modifier.pointerInput(Unit) {
            awaitEachGesture {
                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                lastInteractionMs = SystemClock.elapsedRealtime()
            }
        }
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(safeContentPadding(horizontal = if (isLandscape) 24.dp else 16.dp, top = 10.dp, bottom = 24.dp)),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                StatusDot(isLive = snapshot.isRecording || snapshot.isSessionRecording)
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "$serverName · Deck",
                        style = MaterialTheme.typography.titleLarge,
                        color = AppColors.TextPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = HomeControlLabels.subheadline(snapshot),
                        style = MaterialTheme.typography.bodySmall,
                        color = AppColors.TextSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                GlassIconButton(
                    icon = Icons.Rounded.Tune,
                    contentDescription = "Customise Deck",
                    onClick = { showCustomizeDialog = true }
                )
                GlassButton(
                    text = "Exit Deck",
                    icon = Icons.Rounded.Close,
                    onClick = onExitDeckMode,
                    contentPadding = PaddingValues(horizontal = 14.dp, vertical = 10.dp)
                )
            }

            if (orderedVisibleSpecs.isEmpty()) {
                GlassCard(modifier = Modifier.fillMaxWidth()) {
                    Text(
                        text = "All tiles are hidden. Tap Customise to show tiles on your Deck.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = AppColors.TextSecondary,
                        modifier = Modifier.padding(20.dp)
                    )
                }
            } else {
                val columns = if (isLandscape) 3 else 2
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    orderedVisibleSpecs.chunked(columns).forEach { row ->
                        Row(
                            modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Min),
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            row.forEach { spec ->
                                ActionTile(
                                    title = spec.title,
                                    subtitle = spec.subtitle,
                                    icon = iconFor(spec.control, snapshot),
                                    onClick = { onControl(spec.control) },
                                    tone = spec.tone,
                                    isEnabled = spec.isEnabled,
                                    isLoading = spec.isLoading,
                                    minHeight = if (isLandscape) 86.dp else 96.dp,
                                    onSecondaryClick = if (spec.hasSecondaryAction) onOpenAudioMixer else null,
                                    modifier = Modifier.weight(1f).fillMaxHeight()
                                )
                            }
                            if (row.size > 1) repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                }
            }

            if (snapshot.isQuickSavePresetsAvailable) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    GlassButton(
                        text = "Save 15s",
                        enabled = snapshot.canSaveQuickReplay,
                        onClick = { onSaveReplayDuration(15) },
                        modifier = Modifier.weight(1f)
                    )
                    GlassButton(
                        text = "Save 60s",
                        enabled = snapshot.canSaveQuickReplay,
                        onClick = { onSaveReplayDuration(60) },
                        modifier = Modifier.weight(1f)
                    )
                }
            }

            PushToMutePad(
                isMuted = snapshot.isMicrophoneMuted,
                onPushToMute = onPushToMute
            )
        }

        ActionFeedbackToast(
            feedback = actionFeedback,
            onDismiss = onDismissActionFeedback,
            modifier = Modifier
                .align(Alignment.TopCenter)
                .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
                .padding(horizontal = 16.dp, vertical = 10.dp)
                .widthIn(max = 520.dp)
        )

        if (dimAlpha > 0.01f) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = dimAlpha))
                    .then(
                        if (isOledDimmed) {
                            Modifier.pointerInput(Unit) {
                                detectTapGestures {
                                    lastInteractionMs = SystemClock.elapsedRealtime()
                                    isOledDimmed = false
                                }
                            }
                        } else {
                            Modifier
                        }
                    ),
                contentAlignment = Alignment.BottomCenter
            ) {
                if (isOledDimmed) {
                    Text(
                        text = "OLED Dimmed · Tap anywhere to wake",
                        style = MaterialTheme.typography.labelMedium,
                        color = Color.White.copy(alpha = 0.45f),
                        modifier = Modifier.padding(bottom = 32.dp)
                    )
                }
            }
        }
    }

    if (showCustomizeDialog) {
        DeckCustomizationDialog(
            deckConfig = deckConfig,
            onMoveTile = onMoveDeckTile,
            onSetTileVisible = onSetDeckTileVisible,
            onSetOledAutoDim = onSetDeckOledAutoDim,
            onSetVolumeButtonSave = onSetDeckVolumeButtonSave,
            onReset = onResetDeckConfig,
            onDismiss = { showCustomizeDialog = false }
        )
    }
}

@Composable
private fun PushToMutePad(
    isMuted: Boolean,
    onPushToMute: (Boolean) -> Unit
) {
    val view = LocalView.current
    var isHolding by remember { mutableStateOf(false) }
    val active = isHolding || isMuted

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(84.dp)
            .glass(
                RoundedCornerShape(AppRadii.Large.dp),
                if (isHolding) AppColors.Danger.copy(alpha = 0.28f)
                else if (isMuted) AppColors.Warning.copy(alpha = 0.16f)
                else AppColors.SurfaceGlassSubtle
            )
            .pointerInput(Unit) {
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false)
                    isHolding = true
                    CompanionHaptics.performTap(view)
                    onPushToMute(true)
                    waitForUpOrCancellation()
                    isHolding = false
                    CompanionHaptics.performTap(view)
                    onPushToMute(false)
                }
            },
        contentAlignment = Alignment.Center
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Icon(
                imageVector = Icons.Rounded.MicOff,
                contentDescription = null,
                tint = if (isHolding) AppColors.Danger else if (active) AppColors.Warning else AppTheme.palette.accent,
                modifier = Modifier.size(24.dp)
            )
            Column {
                Text(
                    text = if (isHolding) "Microphone Muted (Hold)" else "Hold to Mute Mic",
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                    color = AppColors.TextPrimary
                )
                Text(
                    text = "Release to unmute",
                    style = MaterialTheme.typography.labelSmall,
                    color = AppColors.TextSecondary
                )
            }
        }
    }
}

@Composable
private fun DeckCustomizationDialog(
    deckConfig: DeckConfig,
    onMoveTile: (HomeControl, Int) -> Unit,
    onSetTileVisible: (HomeControl, Boolean) -> Unit,
    onSetOledAutoDim: (Boolean) -> Unit,
    onSetVolumeButtonSave: (Boolean) -> Unit,
    onReset: () -> Unit,
    onDismiss: () -> Unit
) {
    GlassDialog(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .fillMaxWidth(0.92f)
                .widthIn(max = 480.dp)
                .glass(RoundedCornerShape(AppRadii.Large.dp), AppTheme.palette.surfaceElevated)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "Customise Deck",
                    style = MaterialTheme.typography.titleLarge,
                    color = AppColors.TextPrimary,
                    modifier = Modifier.weight(1f)
                )
                GlassIconButton(
                    icon = Icons.Rounded.Close,
                    contentDescription = "Close",
                    onClick = onDismiss,
                    tint = AppColors.TextSecondary,
                    size = 34.dp
                )
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                GlassCard(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(AppRadii.Medium.dp)
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        deckConfig.tileOrder.forEachIndexed { index, control ->
                            val visible = deckConfig.isTileVisible(control)
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 14.dp, vertical = 10.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Text(
                                    text = deckControlLabel(control),
                                    style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Medium),
                                    color = if (visible) AppColors.TextPrimary else AppColors.TextTertiary,
                                    modifier = Modifier.weight(1f)
                                )
                                Box(
                                    modifier = Modifier
                                        .size(32.dp)
                                        .glassPressable(
                                            onClick = { onMoveTile(control, -1) },
                                            enabled = index > 0,
                                            shape = CircleShape
                                        ),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.ArrowUpward,
                                        contentDescription = "Move up",
                                        tint = AppColors.TextSecondary,
                                        modifier = Modifier.size(16.dp)
                                    )
                                }
                                Box(
                                    modifier = Modifier
                                        .size(32.dp)
                                        .glassPressable(
                                            onClick = { onMoveTile(control, +1) },
                                            enabled = index < deckConfig.tileOrder.lastIndex,
                                            shape = CircleShape
                                        ),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.ArrowDownward,
                                        contentDescription = "Move down",
                                        tint = AppColors.TextSecondary,
                                        modifier = Modifier.size(16.dp)
                                    )
                                }
                                Box(
                                    modifier = Modifier
                                        .size(32.dp)
                                        .glassPressable(
                                            onClick = { onSetTileVisible(control, !visible) },
                                            shape = CircleShape
                                        ),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(
                                        imageVector = if (visible) Icons.Rounded.Visibility else Icons.Rounded.VisibilityOff,
                                        contentDescription = if (visible) "Hide tile" else "Show tile",
                                        tint = if (visible) AppTheme.palette.accent else AppColors.TextTertiary,
                                        modifier = Modifier.size(18.dp)
                                    )
                                }
                            }
                            if (index < deckConfig.tileOrder.lastIndex) RowSeparator(startIndent = 14.dp)
                        }
                    }
                }

                GlassCard(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(AppRadii.Medium.dp)
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        DeckOptionSwitchRow(
                            title = "OLED Auto-Dim (30s)",
                            subtitle = "Dim screen after 30s idle; tap anywhere to wake",
                            checked = deckConfig.oledAutoDimEnabled,
                            onToggle = { onSetOledAutoDim(!deckConfig.oledAutoDimEnabled) }
                        )
                        RowSeparator(startIndent = 14.dp)
                        DeckOptionSwitchRow(
                            title = "Volume Button Save",
                            subtitle = "Press hardware volume keys to Save Replay in Deck Mode",
                            checked = deckConfig.volumeButtonSaveEnabled,
                            onToggle = { onSetVolumeButtonSave(!deckConfig.volumeButtonSaveEnabled) }
                        )
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                GlassButton(
                    text = "Reset",
                    onClick = onReset,
                    contentColor = AppColors.TextSecondary,
                    modifier = Modifier.weight(1f)
                )
                GlassButton(
                    text = "Done",
                    onClick = onDismiss,
                    modifier = Modifier.weight(1f)
                )
            }
        }
    }
}

@Composable
private fun DeckOptionSwitchRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onToggle: () -> Unit
) {
    val palette = AppTheme.palette
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .toggleable(value = checked, role = Role.Switch, onValueChange = { onToggle() })
            .padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
                color = AppColors.TextPrimary
            )
            Text(
                text = subtitle,
                style = MaterialTheme.typography.labelSmall,
                color = AppColors.TextSecondary
            )
        }
        Switch(
            checked = checked,
            onCheckedChange = null,
            colors = SwitchDefaults.colors(
                checkedThumbColor = palette.onAccent,
                checkedTrackColor = palette.accent,
                checkedBorderColor = palette.accent,
                uncheckedThumbColor = AppColors.TextSecondary,
                uncheckedTrackColor = AppColors.SurfaceGlass,
                uncheckedBorderColor = AppColors.GlassBorder
            )
        )
    }
}

private fun deckControlLabel(control: HomeControl): String = when (control) {
    HomeControl.SaveReplay -> "Save Replay"
    HomeControl.SaveExtendedReplay -> "Save Extended Replay"
    HomeControl.ReplayBuffer -> "Start / Stop Buffer"
    HomeControl.Session -> "Record Session"
    HomeControl.Microphone -> "Microphone"
    HomeControl.SystemAudio -> "System Audio"
    HomeControl.Camera -> "Camera Overlay"
}
