package com.replaymac.companion.ui.screens

import android.content.res.Configuration
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.DesktopMac
import androidx.compose.material.icons.rounded.Mouse
import androidx.compose.material.icons.rounded.SportsEsports
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.replaymac.companion.data.model.CompanionDisplayInfo
import com.replaymac.companion.data.model.CompanionProfileSummary
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.ui.components.GlassCard
import com.replaymac.companion.ui.components.RowSeparator
import com.replaymac.companion.ui.components.SectionHeader
import com.replaymac.companion.ui.components.glass
import com.replaymac.companion.ui.components.glassPressable
import com.replaymac.companion.ui.theme.AppColors
import com.replaymac.companion.ui.theme.AppRadii
import com.replaymac.companion.ui.theme.AppTheme

private val cameraPositions = listOf(
    "topLeft" to "Top Left",
    "topRight" to "Top Right",
    "bottomLeft" to "Bottom Left",
    "bottomRight" to "Bottom Right"
)

private val cameraSizes = listOf(
    "small" to "Small",
    "medium" to "Medium",
    "large" to "Large"
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CaptureSetupBottomSheet(
    snapshot: CompanionStateSnapshot,
    onSelectDisplay: (String) -> Unit,
    onApplyProfile: (String) -> Unit,
    onToggleCursor: () -> Unit = {},
    onToggleAutoRecordGames: () -> Unit = {},
    onSetCameraLayout: (String?, String?) -> Unit = { _, _ -> },
    onDismiss: () -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val configuration = LocalConfiguration.current
    val isLandscape = configuration.orientation == Configuration.ORIENTATION_LANDSCAPE

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        sheetMaxWidth = if (isLandscape) 760.dp else 640.dp,
        containerColor = AppTheme.palette.card,
        contentColor = AppColors.TextPrimary,
        shape = RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp),
        dragHandle = {
            Box(
                Modifier
                    .padding(top = if (isLandscape) 8.dp else 10.dp, bottom = if (isLandscape) 8.dp else 14.dp)
                    .size(width = 40.dp, height = if (isLandscape) 4.dp else 5.dp)
                    .background(AppColors.TextTertiary, CircleShape)
            )
        }
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    text = "Capture Setup",
                    style = MaterialTheme.typography.titleLarge,
                    color = AppColors.TextPrimary
                )
                Text(
                    text = "Switch displays, profiles, cursor visibility, camera layout, and auto-record.",
                    style = MaterialTheme.typography.bodySmall,
                    color = AppColors.TextSecondary
                )
            }

            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                SectionHeader(title = "Capture Display")

                if (snapshot.displays.isEmpty()) {
                    EmptySetupInfoBox(
                        message = snapshot.capturedDisplayName?.let {
                            "Capturing $it."
                        } ?: "No external displays reported by ReplayMac."
                    )
                } else {
                    GlassCard(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(AppRadii.Medium.dp)
                    ) {
                        Column(modifier = Modifier.fillMaxWidth()) {
                            snapshot.displays.forEachIndexed { index, display ->
                                DisplayOptionRow(
                                    display = display,
                                    isFallback = display.isActive && snapshot.isUsingFallbackDisplay,
                                    onSelect = { onSelectDisplay(display.id) }
                                )
                                if (index < snapshot.displays.lastIndex) {
                                    RowSeparator(startIndent = 56.dp)
                                }
                            }
                        }
                    }
                }
            }

            if (snapshot.isCaptureProfilesAvailable || snapshot.profiles.isNotEmpty()) {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    SectionHeader(title = "Capture Profiles")

                    if (snapshot.profiles.isEmpty()) {
                        EmptySetupInfoBox(
                            message = "No capture profiles configured on your Mac. Create profiles in ReplayMac Settings to switch presets remotely."
                        )
                    } else {
                        GlassCard(
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(AppRadii.Medium.dp)
                        ) {
                            Column(modifier = Modifier.fillMaxWidth()) {
                                snapshot.profiles.forEachIndexed { index, profile ->
                                    ProfileOptionRow(
                                        profile = profile,
                                        onSelect = { onApplyProfile(profile.id) }
                                    )
                                    if (index < snapshot.profiles.lastIndex) {
                                        RowSeparator(startIndent = 56.dp)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                SectionHeader(title = "Capture Controls")
                GlassCard(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(AppRadii.Medium.dp)
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        CaptureToggleRow(
                            title = "Show Mouse Cursor",
                            subtitle = "Include pointer movement in saved clips",
                            icon = Icons.Rounded.Mouse,
                            checked = snapshot.showCursorInRecordings,
                            onToggle = onToggleCursor
                        )
                        if (snapshot.isAutoRecordGamesAvailable) {
                            RowSeparator(startIndent = 56.dp)
                            val gameSubtitle = when {
                                snapshot.autoRecordGamesEnabled && !snapshot.activeGameName.isNullOrBlank() ->
                                    "Active · ${snapshot.activeGameName}"
                                snapshot.autoRecordGamesEnabled -> "Waiting for a game…"
                                else -> "Automatically start buffer when a game launches"
                            }
                            CaptureToggleRow(
                                title = "Auto-Record Games",
                                subtitle = gameSubtitle,
                                icon = Icons.Rounded.SportsEsports,
                                checked = snapshot.autoRecordGamesEnabled,
                                onToggle = onToggleAutoRecordGames
                            )
                        }
                    }
                }
            }

            if (snapshot.isCameraOverlayAvailable) {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    SectionHeader(title = "Camera Overlay Layout")
                    GlassCard(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(AppRadii.Medium.dp)
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                Text(
                                    text = "Position",
                                    style = MaterialTheme.typography.labelMedium,
                                    color = AppColors.TextSecondary
                                )
                                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                    cameraPositions.chunked(2).forEach { row ->
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                                        ) {
                                            row.forEach { (wire, label) ->
                                                val selected = snapshot.cameraOverlayPosition == wire
                                                PickerPill(
                                                    label = label,
                                                    selected = selected,
                                                    onClick = {
                                                        onSetCameraLayout(wire, snapshot.cameraOverlaySize)
                                                    },
                                                    modifier = Modifier.weight(1f)
                                                )
                                            }
                                        }
                                    }
                                }
                            }

                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                Text(
                                    text = "Size",
                                    style = MaterialTheme.typography.labelMedium,
                                    color = AppColors.TextSecondary
                                )
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    cameraSizes.forEach { (wire, label) ->
                                        val selected = snapshot.cameraOverlaySize == wire
                                        PickerPill(
                                            label = label,
                                            selected = selected,
                                            onClick = {
                                                onSetCameraLayout(snapshot.cameraOverlayPosition, wire)
                                            },
                                            modifier = Modifier.weight(1f)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CaptureToggleRow(
    title: String,
    subtitle: String,
    icon: ImageVector,
    checked: Boolean,
    onToggle: () -> Unit
) {
    val palette = AppTheme.palette
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .toggleable(value = checked, role = Role.Switch, onValueChange = { onToggle() })
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier
                .size(32.dp)
                .background(
                    if (checked) palette.accent.copy(alpha = 0.18f) else AppColors.SurfaceGlass,
                    RoundedCornerShape(8.dp)
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = if (checked) palette.accent else AppColors.TextSecondary,
                modifier = Modifier.size(18.dp)
            )
        }

        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
                color = AppColors.TextPrimary
            )
            Text(
                text = subtitle,
                style = MaterialTheme.typography.labelSmall,
                color = AppColors.TextSecondary,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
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

@Composable
private fun PickerPill(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val palette = AppTheme.palette
    Box(
        modifier = modifier
            .glassPressable(onClick = onClick, shape = RoundedCornerShape(AppRadii.Small.dp))
            .glass(
                RoundedCornerShape(AppRadii.Small.dp),
                if (selected) palette.accent else AppColors.SurfaceGlassSubtle
            )
            .padding(horizontal = 12.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
            color = if (selected) palette.onAccent else AppColors.TextPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
private fun DisplayOptionRow(
    display: CompanionDisplayInfo,
    isFallback: Boolean,
    onSelect: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .glassPressable(
                onClick = onSelect,
                enabled = display.isConnected,
                shape = RoundedCornerShape(0.dp)
            )
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier
                .size(32.dp)
                .background(
                    if (display.isActive) AppTheme.palette.accent.copy(alpha = 0.18f) else AppColors.SurfaceGlass,
                    RoundedCornerShape(8.dp)
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = Icons.Rounded.DesktopMac,
                contentDescription = null,
                tint = if (display.isActive) AppTheme.palette.accent else AppColors.TextSecondary,
                modifier = Modifier.size(18.dp)
            )
        }

        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = display.name,
                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
                color = AppColors.TextPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            val statusSubtitle = when {
                !display.isConnected -> "Disconnected"
                display.isActive && isFallback -> "Capturing (Fallback)"
                display.isActive -> "Active display"
                else -> "Tap to switch"
            }
            Text(
                text = statusSubtitle,
                style = MaterialTheme.typography.labelSmall,
                color = if (display.isActive) AppTheme.palette.accent else AppColors.TextSecondary
            )
        }

        if (display.isActive) {
            ActiveBadge()
        }
    }
}

@Composable
private fun ProfileOptionRow(
    profile: CompanionProfileSummary,
    onSelect: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .glassPressable(onClick = onSelect, shape = RoundedCornerShape(0.dp))
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier
                .size(32.dp)
                .background(
                    if (profile.isActive) AppTheme.palette.accent.copy(alpha = 0.18f) else AppColors.SurfaceGlass,
                    RoundedCornerShape(8.dp)
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = Icons.Rounded.Tune,
                contentDescription = null,
                tint = if (profile.isActive) AppTheme.palette.accent else AppColors.TextSecondary,
                modifier = Modifier.size(18.dp)
            )
        }

        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = profile.name,
                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
                color = AppColors.TextPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            if (profile.summary.isNotBlank()) {
                Text(
                    text = profile.summary,
                    style = MaterialTheme.typography.labelSmall,
                    color = AppColors.TextSecondary,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }

        if (profile.isActive) {
            ActiveBadge()
        }
    }
}

@Composable
private fun ActiveBadge() {
    Row(
        modifier = Modifier
            .background(AppTheme.palette.accent.copy(alpha = 0.18f), CircleShape)
            .padding(horizontal = 10.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp)
    ) {
        Icon(
            imageVector = Icons.Rounded.Check,
            contentDescription = "Active",
            tint = AppTheme.palette.accent,
            modifier = Modifier.size(14.dp)
        )
        Text(
            text = "Active",
            style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
            color = AppTheme.palette.accent
        )
    }
}

@Composable
private fun EmptySetupInfoBox(message: String) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .glass(RoundedCornerShape(AppRadii.Medium.dp), AppColors.SurfaceGlassSubtle, rimAlpha = 0.6f)
            .padding(16.dp)
    ) {
        Text(
            text = message,
            style = MaterialTheme.typography.bodySmall,
            color = AppColors.TextSecondary
        )
    }
}
