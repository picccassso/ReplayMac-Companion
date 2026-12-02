package com.replaymac.companion.ui.screens

import android.content.res.Configuration
import android.graphics.BitmapFactory
import android.util.Base64
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.ContentCut
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Movie
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarBorder
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.replaymac.companion.data.media.ClipMediaDownloader
import com.replaymac.companion.data.model.CompanionClipSummary
import com.replaymac.companion.data.repository.ClipMediaState
import com.replaymac.companion.ui.components.AccentButton
import com.replaymac.companion.ui.components.ClipVideoPlayer
import com.replaymac.companion.ui.components.GlassButton
import com.replaymac.companion.ui.components.GlassCard
import com.replaymac.companion.ui.components.GlassDialog
import com.replaymac.companion.ui.components.GlassIconButton
import com.replaymac.companion.ui.components.GlassTextField
import com.replaymac.companion.ui.components.clipDetailLine
import com.replaymac.companion.ui.components.glass
import com.replaymac.companion.ui.components.glassPressable
import com.replaymac.companion.ui.theme.AppColors
import com.replaymac.companion.ui.theme.AppRadii
import com.replaymac.companion.ui.theme.AppTheme
import kotlinx.coroutines.launch

private val presetClipTags = listOf("Highlight", "Funny", "Clutch", "Bug")

private enum class PendingTransferMode { SAVE_GALLERY, SHARE }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ClipDetailsBottomSheet(
    clip: CompanionClipSummary,
    thumbnailBase64: String?,
    isDemo: Boolean = false,
    mediaState: ClipMediaState = ClipMediaState.Idle,
    onRequestClipMedia: (String) -> Unit = {},
    onClearClipMedia: (String) -> Unit = {},
    onPostFeedback: (String, String, String) -> Unit = { _, _, _ -> },
    onToggleFavorite: (String) -> Unit = {},
    onUpdateMetadata: (String, Boolean?, List<String>?, String?) -> Unit = { _, _, _, _ -> },
    onRenameClip: (String, String) -> Unit = { _, _ -> },
    onRevealInFinder: (String) -> Unit,
    onDeleteClip: (String) -> Unit,
    onDismiss: () -> Unit,
    onTrimClip: (String) -> Unit = {},
    onCopyClip: (String) -> Unit = {}
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    var showDeleteConfirmation by remember { mutableStateOf(false) }
    var showRenameDialog by remember { mutableStateOf(false) }
    var copiedToMac by remember(clip.id) { mutableStateOf(false) }
    var isPlayingVideo by remember(clip.id) { mutableStateOf(false) }
    var demoPlayMessage by remember(clip.id) { mutableStateOf(false) }

    var downloadProgress by remember(clip.id) { mutableStateOf<Float?>(null) }
    var transferError by remember(clip.id) { mutableStateOf<String?>(null) }
    var pendingTransfer by remember(clip.id) { mutableStateOf<PendingTransferMode?>(null) }

    val configuration = LocalConfiguration.current
    val isLandscape = configuration.orientation == Configuration.ORIENTATION_LANDSCAPE

    DisposableEffect(clip.id) {
        onDispose { onClearClipMedia(clip.id) }
    }

    val bitmap: ImageBitmap? = remember(thumbnailBase64) {
        if (!thumbnailBase64.isNullOrEmpty()) {
            try {
                val bytes = Base64.decode(thumbnailBase64, Base64.DEFAULT)
                val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                bmp?.asImageBitmap()
            } catch (_: Exception) {
                null
            }
        } else null
    }

    fun startTransfer(mode: PendingTransferMode) {
        if (isDemo) {
            demoPlayMessage = true
            return
        }
        transferError = null
        val ready = mediaState as? ClipMediaState.Ready
        if (ready != null) {
            pendingTransfer = null
            val resolvedFilename = ready.filename.ifBlank { clip.filename }
            val resolvedMimeType = ready.mimeType.ifBlank {
                if (clip.isScreenshot) "image/png" else "video/mp4"
            }
            scope.launch {
                downloadProgress = 0f
                val downloaded = ClipMediaDownloader.downloadToCache(
                    context = context,
                    url = ready.url,
                    filename = resolvedFilename,
                    onProgress = { progress -> downloadProgress = progress }
                )
                downloaded.onSuccess { file ->
                    if (mode == PendingTransferMode.SAVE_GALLERY) {
                        ClipMediaDownloader.saveToGallery(context, file, resolvedFilename, resolvedMimeType)
                            .onSuccess {
                                onPostFeedback("success", "Saved to Gallery", clip.filename)
                            }
                            .onFailure { err ->
                                transferError = err.message ?: "Failed to save to Gallery"
                            }
                    } else {
                        ClipMediaDownloader.shareClip(context, file, resolvedMimeType)
                    }
                }.onFailure { err ->
                    transferError = err.message ?: "Download failed"
                }
                downloadProgress = null
            }
        } else {
            pendingTransfer = mode
            onRequestClipMedia(clip.id)
        }
    }

    // Resume a pending save/share once the Mac replies with clip_media_response.
    LaunchedEffect(mediaState, pendingTransfer, downloadProgress) {
        val pending = pendingTransfer ?: return@LaunchedEffect
        when (mediaState) {
            is ClipMediaState.Ready -> {
                if (downloadProgress == null) {
                    startTransfer(pending)
                }
            }
            is ClipMediaState.Error -> {
                pendingTransfer = null
            }
            else -> {}
        }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        sheetMaxWidth = if (isLandscape) 860.dp else 640.dp,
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
        if (isLandscape) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp)
                    .padding(bottom = 20.dp),
                horizontalArrangement = Arrangement.spacedBy(20.dp),
                verticalAlignment = Alignment.Top
            ) {
                Column(
                    modifier = Modifier.weight(1.05f),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    ClipMediaArea(
                        clip = clip,
                        bitmap = bitmap,
                        isDemo = isDemo,
                        isPlayingVideo = isPlayingVideo,
                        mediaState = mediaState,
                        demoPlayMessage = demoPlayMessage,
                        onPlayRequested = {
                            if (isDemo) {
                                demoPlayMessage = true
                            } else {
                                isPlayingVideo = true
                                if (mediaState !is ClipMediaState.Ready) {
                                    onRequestClipMedia(clip.id)
                                }
                            }
                        }
                    )
                    MediaTransferRow(
                        isScreenshot = clip.isScreenshot,
                        downloadProgress = downloadProgress,
                        transferError = transferError,
                        isRequesting = mediaState is ClipMediaState.Loading && !isPlayingVideo,
                        onSaveToGallery = { startTransfer(PendingTransferMode.SAVE_GALLERY) },
                        onShare = { startTransfer(PendingTransferMode.SHARE) }
                    )
                }

                Column(
                    modifier = Modifier
                        .weight(1f)
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    ClipInfoHeader(
                        clip = clip,
                        isCompact = true,
                        onToggleFavorite = { onToggleFavorite(clip.id) },
                        onRenameRequested = { showRenameDialog = true }
                    )
                    ClipMetadataSection(
                        clip = clip,
                        onUpdateMetadata = { tags, note -> onUpdateMetadata(clip.id, null, tags, note) }
                    )
                    ClipActions(
                        clip = clip,
                        copiedToMac = copiedToMac,
                        onRevealInFinder = onRevealInFinder,
                        onTrimClip = onTrimClip,
                        onCopyClip = { clipId ->
                            onCopyClip(clipId)
                            copiedToMac = true
                        },
                        onDeleteRequested = { showDeleteConfirmation = true },
                        onDismiss = onDismiss,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        } else {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                ClipMediaArea(
                    clip = clip,
                    bitmap = bitmap,
                    isDemo = isDemo,
                    isPlayingVideo = isPlayingVideo,
                    mediaState = mediaState,
                    demoPlayMessage = demoPlayMessage,
                    onPlayRequested = {
                        if (isDemo) {
                            demoPlayMessage = true
                        } else {
                            isPlayingVideo = true
                            if (mediaState !is ClipMediaState.Ready) {
                                onRequestClipMedia(clip.id)
                            }
                        }
                    },
                    modifier = Modifier.fillMaxWidth()
                )

                MediaTransferRow(
                    isScreenshot = clip.isScreenshot,
                    downloadProgress = downloadProgress,
                    transferError = transferError,
                    isRequesting = mediaState is ClipMediaState.Loading && !isPlayingVideo,
                    onSaveToGallery = { startTransfer(PendingTransferMode.SAVE_GALLERY) },
                    onShare = { startTransfer(PendingTransferMode.SHARE) }
                )

                ClipInfoHeader(
                    clip = clip,
                    isCompact = false,
                    onToggleFavorite = { onToggleFavorite(clip.id) },
                    onRenameRequested = { showRenameDialog = true }
                )

                ClipMetadataSection(
                    clip = clip,
                    onUpdateMetadata = { tags, note -> onUpdateMetadata(clip.id, null, tags, note) }
                )

                ClipActions(
                    clip = clip,
                    copiedToMac = copiedToMac,
                    onRevealInFinder = onRevealInFinder,
                    onTrimClip = onTrimClip,
                    onCopyClip = { clipId ->
                        onCopyClip(clipId)
                        copiedToMac = true
                    },
                    onDeleteRequested = { showDeleteConfirmation = true },
                    onDismiss = onDismiss,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }

    if (showRenameDialog) {
        RenameClipDialog(
            currentName = clip.filename.substringBeforeLast("."),
            isScreenshot = clip.isScreenshot,
            onConfirm = { newName ->
                showRenameDialog = false
                onRenameClip(clip.id, newName)
            },
            onDismiss = { showRenameDialog = false }
        )
    }

    if (showDeleteConfirmation) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirmation = false },
            title = { Text(if (clip.isScreenshot) "Delete this screenshot?" else "Delete this clip?") },
            text = { Text("\u201c${clip.filename}\u201d will be moved to the Trash on your Mac.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        showDeleteConfirmation = false
                        onDeleteClip(clip.id)
                        onDismiss()
                    }
                ) {
                    Text("Delete", color = AppColors.Danger, style = MaterialTheme.typography.labelLarge)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirmation = false }) {
                    Text("Cancel", color = AppTheme.palette.accent, style = MaterialTheme.typography.labelLarge)
                }
            },
            containerColor = AppTheme.palette.card,
            shape = RoundedCornerShape(28.dp),
            titleContentColor = AppColors.TextPrimary,
            textContentColor = AppColors.TextSecondary
        )
    }
}

@Composable
private fun ClipMediaArea(
    clip: CompanionClipSummary,
    bitmap: ImageBitmap?,
    isDemo: Boolean,
    isPlayingVideo: Boolean,
    mediaState: ClipMediaState,
    demoPlayMessage: Boolean,
    onPlayRequested: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(16f / 9f)
                .clip(RoundedCornerShape(18.dp))
                .background(Color.Black),
            contentAlignment = Alignment.Center
        ) {
            when {
                !clip.isScreenshot && isPlayingVideo && mediaState is ClipMediaState.Ready -> {
                    ClipVideoPlayer(
                        videoUrl = mediaState.url,
                        modifier = Modifier.fillMaxSize()
                    )
                }
                else -> {
                    if (bitmap != null) {
                        Image(
                            bitmap = bitmap,
                            contentDescription = clip.filename,
                            modifier = Modifier.fillMaxSize(),
                            contentScale = ContentScale.Fit
                        )
                    } else {
                        Icon(
                            imageVector = if (clip.isScreenshot) Icons.Rounded.Image else Icons.Rounded.Movie,
                            contentDescription = null,
                            tint = Color.White.copy(alpha = 0.35f),
                            modifier = Modifier.size(44.dp)
                        )
                    }

                    if (!clip.isScreenshot) {
                        if (isPlayingVideo && mediaState is ClipMediaState.Loading) {
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(Color.Black.copy(alpha = 0.45f)),
                                contentAlignment = Alignment.Center
                            ) {
                                CircularProgressIndicator(
                                    modifier = Modifier.size(34.dp),
                                    color = AppTheme.palette.accent,
                                    strokeWidth = 2.5.dp
                                )
                            }
                        } else {
                            Box(
                                modifier = Modifier
                                    .size(54.dp)
                                    .glassPressable(onClick = onPlayRequested, shape = CircleShape)
                                    .background(Color.Black.copy(alpha = 0.65f), CircleShape),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.PlayArrow,
                                    contentDescription = "Play clip",
                                    tint = Color.White,
                                    modifier = Modifier.size(32.dp)
                                )
                            }
                        }
                    }
                }
            }
        }

        if (demoPlayMessage || isDemo && mediaState is ClipMediaState.Error) {
            Text(
                text = if (clip.isScreenshot) {
                    "Downloading and sharing screenshots requires a live connection to ReplayCap on your Mac."
                } else {
                    "Demo mode: video streaming and downloading require a live Mac connection."
                },
                style = MaterialTheme.typography.labelSmall,
                color = AppColors.Warning
            )
        } else if (mediaState is ClipMediaState.Error) {
            Text(
                text = mediaState.message,
                style = MaterialTheme.typography.labelSmall,
                color = AppColors.Danger
            )
        }
    }
}

@Composable
private fun MediaTransferRow(
    isScreenshot: Boolean,
    downloadProgress: Float?,
    transferError: String?,
    isRequesting: Boolean,
    onSaveToGallery: () -> Unit,
    onShare: () -> Unit
) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            GlassButton(
                text = when {
                    downloadProgress != null -> if (isScreenshot) "Downloading PNG…" else "Saving…"
                    else -> "Save to Gallery"
                },
                icon = Icons.Rounded.Download,
                enabled = downloadProgress == null && !isRequesting,
                onClick = onSaveToGallery,
                modifier = Modifier.weight(1f)
            )
            GlassButton(
                text = "Share",
                icon = Icons.Rounded.Share,
                enabled = downloadProgress == null && !isRequesting,
                onClick = onShare,
                modifier = Modifier.weight(1f)
            )
        }
        if (downloadProgress != null) {
            LinearProgressIndicator(
                progress = { downloadProgress.coerceIn(0f, 1f) },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(4.dp)
                    .clip(CircleShape),
                color = AppTheme.palette.accent,
                trackColor = AppColors.SurfaceGlass
            )
        }
        if (!transferError.isNullOrBlank()) {
            Text(
                text = transferError,
                style = MaterialTheme.typography.labelSmall,
                color = AppColors.Danger
            )
        }
    }
}

@Composable
private fun ClipInfoHeader(
    clip: CompanionClipSummary,
    isCompact: Boolean,
    onToggleFavorite: () -> Unit,
    onRenameRequested: () -> Unit,
    modifier: Modifier = Modifier
) {
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(
                text = clip.filename.substringBeforeLast("."),
                style = if (isCompact) MaterialTheme.typography.titleMedium else MaterialTheme.typography.titleLarge,
                color = AppColors.TextPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = clipDetailLine(clip),
                style = MaterialTheme.typography.bodySmall,
                color = AppColors.TextSecondary
            )
        }

        GlassIconButton(
            icon = if (clip.isFavorite) Icons.Rounded.Star else Icons.Rounded.StarBorder,
            contentDescription = if (clip.isFavorite) {
                "Remove from favourites"
            } else if (clip.isScreenshot) {
                "Favourite screenshot"
            } else {
                "Favourite clip"
            },
            tint = if (clip.isFavorite) AppColors.Warning else AppColors.TextSecondary,
            selected = false,
            onClick = onToggleFavorite
        )
        GlassIconButton(
            icon = Icons.Rounded.Edit,
            contentDescription = if (clip.isScreenshot) "Rename screenshot" else "Rename clip",
            tint = AppColors.TextSecondary,
            onClick = onRenameRequested
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ClipMetadataSection(
    clip: CompanionClipSummary,
    onUpdateMetadata: (List<String>?, String?) -> Unit
) {
    var customTagInput by remember(clip.id) { mutableStateOf("") }
    var noteDraft by remember(clip.id, clip.note) { mutableStateOf(clip.note) }
    val allTags = remember(clip.tags) { (presetClipTags + clip.tags).distinct() }

    GlassCard(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(AppRadii.Medium.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                text = "Tags",
                style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
                color = AppColors.TextPrimary
            )
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                allTags.forEach { tag ->
                    val selected = clip.tags.any { it.equals(tag, ignoreCase = true) }
                    val palette = AppTheme.palette
                    Row(
                        modifier = Modifier
                            .glassPressable(
                                onClick = {
                                    val updated = if (selected) {
                                        clip.tags.filterNot { it.equals(tag, ignoreCase = true) }
                                    } else {
                                        clip.tags + tag
                                    }
                                    onUpdateMetadata(updated, null)
                                },
                                shape = CircleShape
                            )
                            .glass(
                                CircleShape,
                                if (selected) palette.accent else AppColors.SurfaceGlassSubtle
                            )
                            .padding(horizontal = 11.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text(
                            text = tag,
                            style = MaterialTheme.typography.labelMedium,
                            color = if (selected) palette.onAccent else AppColors.TextPrimary
                        )
                        if (selected && tag !in presetClipTags) {
                            Icon(
                                imageVector = Icons.Rounded.Close,
                                contentDescription = "Remove $tag",
                                tint = palette.onAccent,
                                modifier = Modifier.size(12.dp)
                            )
                        }
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.Bottom
            ) {
                GlassTextField(
                    value = customTagInput,
                    onValueChange = { customTagInput = it },
                    label = "Custom tag",
                    placeholder = "e.g. Ace",
                    modifier = Modifier.weight(1f)
                )
                GlassButton(
                    text = "Add",
                    icon = Icons.Rounded.Add,
                    enabled = customTagInput.isNotBlank(),
                    onClick = {
                        val trimmed = customTagInput.trim()
                        if (trimmed.isNotEmpty() && clip.tags.none { it.equals(trimmed, ignoreCase = true) }) {
                            onUpdateMetadata(clip.tags + trimmed, null)
                        }
                        customTagInput = ""
                    },
                    contentPadding = PaddingValues(horizontal = 14.dp, vertical = 13.dp)
                )
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.Bottom
            ) {
                GlassTextField(
                    value = noteDraft,
                    onValueChange = { noteDraft = it },
                    label = "Note",
                    placeholder = if (clip.isScreenshot) "Add a note about this screenshot…" else "Add a note about this clip…",
                    modifier = Modifier.weight(1f)
                )
                AccentButton(
                    text = "Save",
                    enabled = noteDraft != clip.note,
                    onClick = { onUpdateMetadata(null, noteDraft) },
                    contentPadding = PaddingValues(horizontal = 14.dp, vertical = 13.dp)
                )
            }
        }
    }
}

@Composable
private fun RenameClipDialog(
    currentName: String,
    isScreenshot: Boolean = false,
    onConfirm: (String) -> Unit,
    onDismiss: () -> Unit
) {
    var nameInput by remember(currentName) { mutableStateOf(currentName) }
    GlassDialog(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .fillMaxWidth(0.88f)
                .widthIn(max = 400.dp)
                .glass(RoundedCornerShape(AppRadii.Large.dp), AppTheme.palette.surfaceElevated)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(
                text = if (isScreenshot) "Rename Screenshot" else "Rename Clip",
                style = MaterialTheme.typography.titleLarge,
                color = AppColors.TextPrimary
            )
            GlassTextField(
                value = nameInput,
                onValueChange = { nameInput = it },
                label = "Filename",
                placeholder = if (isScreenshot) "Enter screenshot name" else "Enter clip name"
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                GlassButton(
                    text = "Cancel",
                    onClick = onDismiss,
                    modifier = Modifier.weight(1f)
                )
                AccentButton(
                    text = "Rename",
                    enabled = nameInput.isNotBlank() && nameInput.trim() != currentName,
                    onClick = { onConfirm(nameInput.trim()) },
                    modifier = Modifier.weight(1f)
                )
            }
        }
    }
}

@Composable
private fun ClipActions(
    clip: CompanionClipSummary,
    copiedToMac: Boolean,
    onRevealInFinder: (String) -> Unit,
    onTrimClip: (String) -> Unit,
    onCopyClip: (String) -> Unit,
    onDeleteRequested: () -> Unit,
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            AccentButton(
                text = "Show in Finder",
                icon = Icons.Rounded.Folder,
                onClick = {
                    onRevealInFinder(clip.id)
                    onDismiss()
                },
                modifier = Modifier.weight(1f)
            )
            if (!clip.isScreenshot) {
                GlassButton(
                    text = "Trim on Mac",
                    icon = Icons.Rounded.ContentCut,
                    onClick = {
                        onTrimClip(clip.id)
                        onDismiss()
                    },
                    modifier = Modifier.weight(1f)
                )
            }
        }
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            GlassButton(
                text = if (copiedToMac) "Copied to Mac" else "Copy to Mac",
                icon = if (copiedToMac) Icons.Rounded.Check else Icons.Rounded.ContentCopy,
                contentColor = if (copiedToMac) AppColors.Success else AppColors.TextPrimary,
                tint = if (copiedToMac) AppColors.SuccessContainer else Color.Unspecified,
                onClick = { onCopyClip(clip.id) },
                modifier = Modifier.weight(1f)
            )
            GlassButton(
                text = "Delete",
                icon = Icons.Rounded.Delete,
                contentColor = AppColors.Danger,
                tint = AppColors.Danger.copy(alpha = 0.12f),
                onClick = onDeleteRequested,
                modifier = Modifier.weight(1f)
            )
        }
    }
}
