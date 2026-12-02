import SwiftUI
import UIKit
import AVKit

public struct ClipDetailsBottomSheet: View {
    @Environment(\.themePalette) private var palette

    private static let presetTags = ["Highlight", "Funny", "Clutch", "Bug"]

    public var clip: CompanionClipSummary
    public var thumbnailBase64: String?
    public var connectedHost: String?
    public var isDemo: Bool
    public var clipMediaResponse: CompanionClipMediaResponse?
    public var onRevealInFinder: (String) -> Void
    public var onTrimClip: (String) -> Void
    public var onCopyClip: (String) -> Void
    public var onDeleteClip: (String) -> Void
    public var onToggleFavorite: (String) -> Void
    public var onUpdateMetadata: (String, Bool?, [String]?, String?) -> Void
    public var onRenameClip: (String, String) -> Void
    public var onRequestClipMedia: (String) -> Void
    public var onClearClipMedia: () -> Void
    public var onDismiss: () -> Void

    @State private var showDeleteConfirmation = false
    @State private var showRenameAlert = false
    @State private var renameText = ""
    @State private var newTagText = ""
    @State private var noteText = ""
    @State private var copiedToMac = false

    @State private var pendingMediaAction: PendingMediaAction? = nil
    @State private var player: AVPlayer? = nil
    @State private var mediaErrorMessage: String? = nil
    @State private var downloadProgress: Double? = nil
    @State private var shareFileURL: URL? = nil
    @StateObject private var downloader = ClipMediaDownloader()

    private enum PendingMediaAction {
        case stream
        case share
    }

    public init(
        clip: CompanionClipSummary,
        thumbnailBase64: String?,
        connectedHost: String? = nil,
        isDemo: Bool = false,
        clipMediaResponse: CompanionClipMediaResponse? = nil,
        onRevealInFinder: @escaping (String) -> Void,
        onTrimClip: @escaping (String) -> Void = { _ in },
        onCopyClip: @escaping (String) -> Void = { _ in },
        onDeleteClip: @escaping (String) -> Void,
        onToggleFavorite: @escaping (String) -> Void = { _ in },
        onUpdateMetadata: @escaping (String, Bool?, [String]?, String?) -> Void = { _, _, _, _ in },
        onRenameClip: @escaping (String, String) -> Void = { _, _ in },
        onRequestClipMedia: @escaping (String) -> Void = { _ in },
        onClearClipMedia: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void
    ) {
        self.clip = clip
        self.thumbnailBase64 = thumbnailBase64
        self.connectedHost = connectedHost
        self.isDemo = isDemo
        self.clipMediaResponse = clipMediaResponse
        self.onRevealInFinder = onRevealInFinder
        self.onTrimClip = onTrimClip
        self.onCopyClip = onCopyClip
        self.onDeleteClip = onDeleteClip
        self.onToggleFavorite = onToggleFavorite
        self.onUpdateMetadata = onUpdateMetadata
        self.onRenameClip = onRenameClip
        self.onRequestClipMedia = onRequestClipMedia
        self.onClearClipMedia = onClearClipMedia
        self.onDismiss = onDismiss
    }

    private var thumbnailImage: UIImage? {
        guard let base64 = thumbnailBase64, !base64.isEmpty,
              let data = Data(base64Encoded: base64) else { return nil }
        return UIImage(data: data)
    }

    private var allAvailableTags: [String] {
        var tags = Self.presetTags
        for tag in clip.tags where !tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            tags.append(tag)
        }
        return tags
    }

    public var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            VStack(spacing: 0) {
                Capsule()
                    .fill(AppColors.textTertiary)
                    .frame(width: 40, height: isLandscape ? 4 : 5)
                    .padding(.top, isLandscape ? 8 : 10)
                    .padding(.bottom, isLandscape ? 12 : 16)

                ScrollView(.vertical, showsIndicators: false) {
                    if isLandscape {
                        landscapeLayout(geo: geo)
                    } else {
                        portraitLayout
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(palette.cardColor.ignoresSafeArea())
        }
        .onAppear {
            noteText = clip.note
            renameText = (clip.filename as NSString).deletingPathExtension
        }
        .onDisappear {
            player?.pause()
            player = nil
            downloader.cancel()
            onClearClipMedia()
        }
        .onChange(of: clip.note) { newNote in
            noteText = newNote
        }
        .onChange(of: clipMediaResponse) { response in
            handleClipMediaResponse(response)
        }
        .alert(clip.isScreenshot ? "Delete this screenshot?" : "Delete this clip?", isPresented: $showDeleteConfirmation) {
            Button("Delete", role: .destructive) {
                onDeleteClip(clip.id)
                onDismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("“\(clip.filename)” will be moved to the Trash on your Mac.")
        }
        .alert(clip.isScreenshot ? "Rename Screenshot" : "Rename Clip", isPresented: $showRenameAlert) {
            TextField(clip.isScreenshot ? "Screenshot name" : "Clip name", text: $renameText)
            Button("Save") {
                let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    onRenameClip(clip.id, trimmed)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(clip.isScreenshot ? "Enter a new filename for this screenshot." : "Enter a new filename for this clip.")
        }
        .sheet(isPresented: Binding(
            get: { shareFileURL != nil },
            set: { if !$0 { shareFileURL = nil } }
        )) {
            if let shareFileURL {
                ActivityShareSheet(activityItems: [shareFileURL])
            }
        }
    }

    // MARK: - Layouts

    private func landscapeLayout(geo: GeometryProxy) -> some View {
        let maxThumbnailHeight = max(160, min(geo.size.height * 0.62, 340))

        return HStack(alignment: .top, spacing: 20) {
            VStack(spacing: 10) {
                mediaPreviewView
                    .frame(maxWidth: .infinity, maxHeight: maxThumbnailHeight)
                mediaFeedbackView
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 14) {
                metadataView(isCompact: true)
                tagsAndNoteSection
                landscapeActionButtons
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
    }

    private var portraitLayout: some View {
        VStack(spacing: 16) {
            mediaPreviewView
                .frame(maxWidth: .infinity)

            mediaFeedbackView

            metadataView(isCompact: false)

            tagsAndNoteSection

            portraitActionButtons

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Media Preview & Player

    private var mediaPreviewView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black)

            if let player, !clip.isScreenshot {
                VideoPlayer(player: player)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                if let uiImage = thumbnailImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    Image(systemName: clip.isScreenshot ? "photo" : "film")
                        .font(.system(size: 40))
                        .foregroundColor(AppColors.textTertiary)
                }

                if !clip.isScreenshot {
                    Button(action: requestStream) {
                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(0.62))
                                .frame(width: 56, height: 56)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                                )

                            if pendingMediaAction == .stream {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(.white)
                                    .offset(x: 2)
                            }
                        }
                    }
                    .buttonStyle(GlassPressableStyle())
                    .accessibilityLabel("Play clip")
                }
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
    }

    @ViewBuilder
    private var mediaFeedbackView: some View {
        if let progress = downloadProgress {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(clip.isScreenshot ? "Downloading PNG…" : "Downloading MP4…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(AppColors.textSecondary)
                    Spacer()
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundColor(AppColors.textPrimary)
                }
                ProgressView(value: progress)
                    .tint(palette.accentColor)
            }
            .padding(12)
            .glass(cornerRadius: AppRadii.small)
        }

        if let mediaErrorMessage {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(AppColors.warning)
                Text(mediaErrorMessage)
                    .font(.system(size: 12.5))
                    .foregroundColor(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(10)
            .glass(cornerRadius: AppRadii.small, tint: AppColors.warning.opacity(0.12))
        }
    }

    // MARK: - Metadata, Tags & Note

    private func metadataView(isCompact: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text((clip.filename as NSString).deletingPathExtension)
                    .font(.system(size: isCompact ? 17 : 19, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(clipDetailLine(clip))
                    .font(.system(size: isCompact ? 13 : 14))
                    .foregroundColor(AppColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                CompanionHaptics.tap()
                renameText = (clip.filename as NSString).deletingPathExtension
                showRenameAlert = true
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppColors.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(AppColors.controlPillBackground, in: Circle())
            }
            .buttonStyle(GlassPressableStyle())
            .accessibilityLabel("Rename clip")

            Button {
                CompanionHaptics.tap()
                onToggleFavorite(clip.id)
            } label: {
                Image(systemName: clip.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(clip.isFavorite ? AppColors.warning : AppColors.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(
                        clip.isFavorite ? AppColors.warning.opacity(0.16) : AppColors.controlPillBackground,
                        in: Circle()
                    )
            }
            .buttonStyle(GlassPressableStyle())
            .accessibilityLabel(clip.isFavorite ? "Unfavourite clip" : "Favourite clip")
        }
    }

    private var tagsAndNoteSection: some View {
        GlassCard(cornerRadius: AppRadii.medium, tint: AppColors.surfaceGlassSubtle) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tags")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppColors.textSecondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(allAvailableTags, id: \.self) { tag in
                                let isSelected = clip.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
                                Button {
                                    CompanionHaptics.tap()
                                    toggleTag(tag)
                                } label: {
                                    HStack(spacing: 4) {
                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 10, weight: .bold))
                                        }
                                        Text(tag)
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundColor(isSelected ? palette.onAccentColor : AppColors.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        isSelected ? AnyShapeStyle(palette.accentFill) : AnyShapeStyle(AppColors.controlPillBackground),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(GlassPressableStyle())
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("Add custom tag…", text: $newTagText)
                            .font(.system(size: 13))
                            .foregroundColor(AppColors.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(AppColors.controlPillBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .onSubmit(addCustomTag)

                        Button(action: addCustomTag) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(palette.onAccentColor)
                                .frame(width: 30, height: 30)
                                .background(palette.accentFill, in: Circle())
                        }
                        .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                RowSeparator(startIndent: 0)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Note")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(AppColors.textSecondary)

                        Spacer()

                        if noteText != clip.note {
                            Button("Save Note") {
                                CompanionHaptics.tap()
                                onUpdateMetadata(clip.id, nil, nil, noteText)
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(palette.accentColor)
                        }
                    }

                    TextField("Add a note about this clip…", text: $noteText, axis: .vertical)
                        .font(.system(size: 13))
                        .foregroundColor(AppColors.textPrimary)
                        .lineLimit(1...3)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(AppColors.controlPillBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .onSubmit {
                            onUpdateMetadata(clip.id, nil, nil, noteText)
                        }
                }
            }
            .padding(14)
        }
    }

    // MARK: - Action Buttons

    private var portraitActionButtons: some View {
        VStack(spacing: 10) {
            if clip.isScreenshot {
                HStack(spacing: 12) {
                    saveShareButton(fullWidth: true, isPrimary: true)
                    copyButton(fullWidth: true)
                }
                HStack(spacing: 12) {
                    showInFinderButton(fullWidth: true)
                    deleteButton(fullWidth: true)
                }
            } else {
                HStack(spacing: 12) {
                    playOrStopButton(fullWidth: true)
                    saveShareButton(fullWidth: true)
                }
                HStack(spacing: 12) {
                    showInFinderButton(fullWidth: true)
                    trimButton(fullWidth: true)
                }
                HStack(spacing: 12) {
                    copyButton(fullWidth: true)
                    deleteButton(fullWidth: true)
                }
            }
        }
        .padding(.top, 4)
    }

    private var landscapeActionButtons: some View {
        VStack(spacing: 10) {
            if clip.isScreenshot {
                HStack(spacing: 10) {
                    saveShareButton(fullWidth: true, isPrimary: true)
                    copyButton(fullWidth: true)
                }
                HStack(spacing: 10) {
                    showInFinderButton(fullWidth: true)
                    deleteButton(fullWidth: true)
                }
            } else {
                HStack(spacing: 10) {
                    playOrStopButton(fullWidth: true)
                    saveShareButton(fullWidth: true)
                }
                HStack(spacing: 10) {
                    showInFinderButton(fullWidth: true)
                    trimButton(fullWidth: true)
                }
                HStack(spacing: 10) {
                    copyButton(fullWidth: true)
                    deleteButton(fullWidth: true)
                }
            }
        }
        .padding(.top, 4)
    }

    private func playOrStopButton(fullWidth: Bool) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            if player != nil {
                player?.pause()
                player = nil
            } else {
                requestStream()
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: player != nil ? "stop.fill" : "play.fill")
                    .font(.system(size: 15, weight: .semibold))
                Text(player != nil ? "Stop Video" : "Play")
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(palette.onAccentColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(palette.accentFill, in: RoundedRectangle(cornerRadius: AppRadii.small, style: .continuous))
        }
        .buttonStyle(GlassPressableStyle())
    }

    private func saveShareButton(fullWidth: Bool, isPrimary: Bool = false) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            requestShare()
        }) {
            HStack(spacing: 6) {
                if pendingMediaAction == .share || downloadProgress != nil {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: isPrimary ? palette.onAccentColor : AppColors.textPrimary))
                        .scaleEffect(0.85)
                } else {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                }
                Text("Save / Share")
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(isPrimary ? palette.onAccentColor : AppColors.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .modifier(SaveShareButtonBackgroundModifier(isPrimary: isPrimary, accentFill: palette.accentFill))
        }
        .disabled(downloadProgress != nil)
        .buttonStyle(GlassPressableStyle(enabled: downloadProgress == nil))
    }

    private func showInFinderButton(fullWidth: Bool) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            onRevealInFinder(clip.id)
            onDismiss()
        }) {
            HStack(spacing: 6) {
                Image(systemName: "folder")
                    .font(.system(size: 15, weight: .semibold))
                Text("Show in Finder")
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(AppColors.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .glass(cornerRadius: AppRadii.small)
        }
        .buttonStyle(GlassPressableStyle())
    }

    private func trimButton(fullWidth: Bool) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            onTrimClip(clip.id)
            onDismiss()
        }) {
            HStack(spacing: 6) {
                Image(systemName: "scissors")
                    .font(.system(size: 15, weight: .semibold))
                Text("Trim on Mac")
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(AppColors.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .glass(cornerRadius: AppRadii.small)
        }
        .buttonStyle(GlassPressableStyle())
    }

    private func copyButton(fullWidth: Bool) -> some View {
        Button(action: {
            CompanionHaptics.performOutcome(.success)
            onCopyClip(clip.id)
            copiedToMac = true
        }) {
            HStack(spacing: 6) {
                Image(systemName: copiedToMac ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.system(size: 15, weight: .medium))
                Text(copiedToMac ? "Copied to Mac" : "Copy to Mac")
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(copiedToMac ? AppColors.success : AppColors.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .glass(
                cornerRadius: AppRadii.small,
                tint: copiedToMac ? AppColors.success.opacity(0.14) : nil
            )
        }
        .buttonStyle(GlassPressableStyle())
    }

    private func deleteButton(fullWidth: Bool) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            showDeleteConfirmation = true
        }) {
            HStack(spacing: 6) {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .medium))
                Text("Delete")
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundColor(AppColors.danger)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .glass(cornerRadius: AppRadii.small, tint: AppColors.danger.opacity(0.12))
        }
        .buttonStyle(GlassPressableStyle())
    }

    // MARK: - Helpers

    private func toggleTag(_ tag: String) {
        var updated = clip.tags
        if let idx = updated.firstIndex(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            updated.remove(at: idx)
        } else {
            updated.append(tag)
        }
        onUpdateMetadata(clip.id, nil, updated, nil)
    }

    private func addCustomTag() {
        let trimmed = newTagText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        newTagText = ""
        if !clip.tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            onUpdateMetadata(clip.id, nil, clip.tags + [trimmed], nil)
        }
    }

    private func requestStream() {
        mediaErrorMessage = nil
        if isDemo {
            mediaErrorMessage = "Video streaming requires a live connection to ReplayCap on your Mac."
            return
        }
        pendingMediaAction = .stream
        onRequestClipMedia(clip.id)
    }

    private func requestShare() {
        mediaErrorMessage = nil
        if isDemo {
            mediaErrorMessage = clip.isScreenshot
                ? "Downloading and sharing screenshots requires a live connection to ReplayCap on your Mac."
                : "Downloading and sharing MP4 clips requires a live connection to ReplayCap on your Mac."
            return
        }
        pendingMediaAction = .share
        onRequestClipMedia(clip.id)
    }

    private func handleClipMediaResponse(_ response: CompanionClipMediaResponse?) {
        guard let response, response.clipId == clip.id else { return }
        let action = pendingMediaAction
        pendingMediaAction = nil

        if let error = response.error, !error.isEmpty {
            mediaErrorMessage = error
            return
        }

        guard let host = connectedHost,
              let url = response.mediaURL(connectedHost: host) else {
            mediaErrorMessage = "Could not build media URL for this clip."
            return
        }

        switch action {
        case .stream:
            let avPlayer = AVPlayer(url: url)
            player = avPlayer
            avPlayer.play()

        case .share:
            let filename = response.filename ?? clip.filename
            downloadProgress = 0.0
            downloader.download(
                from: url,
                filename: filename,
                onProgress: { progress in
                    downloadProgress = progress
                },
                onCompletion: { result in
                    downloadProgress = nil
                    switch result {
                    case .success(let localURL):
                        shareFileURL = localURL
                    case .failure(let error):
                        mediaErrorMessage = "Download failed: \(error.localizedDescription)"
                    }
                }
            )

        case .none:
            break
        }
    }
}

private final class ClipMediaDownloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var targetFilename: String = "clip.mp4"
    private var onProgress: ((Double) -> Void)?
    private var onCompletion: ((Result<URL, Error>) -> Void)?

    func download(
        from url: URL,
        filename: String,
        onProgress: @escaping (Double) -> Void,
        onCompletion: @escaping (Result<URL, Error>) -> Void
    ) {
        cancel()
        self.targetFilename = filename
        self.onProgress = onProgress
        self.onCompletion = onCompletion

        let config = URLSessionConfiguration.default
        let urlSession = URLSession(configuration: config, delegate: self, delegateQueue: .main)
        self.session = urlSession
        let downloadTask = urlSession.downloadTask(with: url)
        self.task = downloadTask
        downloadTask.resume()
    }

    func cancel() {
        task?.cancel()
        task = nil
        session?.invalidateAndCancel()
        session = nil
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        onProgress?(fraction)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(targetFilename)
        do {
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.moveItem(at: location, to: dest)
            onCompletion?(.success(dest))
        } catch {
            onCompletion?(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error, (error as NSError).code != NSURLErrorCancelled {
            onCompletion?(.failure(error))
        }
    }
}

private struct SaveShareButtonBackgroundModifier: ViewModifier {
    let isPrimary: Bool
    let accentFill: LinearGradient

    @ViewBuilder
    func body(content: Content) -> some View {
        if isPrimary {
            content.background(accentFill, in: RoundedRectangle(cornerRadius: AppRadii.small, style: .continuous))
        } else {
            content.glass(cornerRadius: AppRadii.small)
        }
    }
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
