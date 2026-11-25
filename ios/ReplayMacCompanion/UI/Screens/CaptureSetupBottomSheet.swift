import SwiftUI

public struct CaptureSetupBottomSheet: View {
    @Environment(\.themePalette) private var palette

    public var snapshot: CompanionStateSnapshot
    public var onSelectDisplay: (String) -> Void
    public var onApplyProfile: (String) -> Void
    public var onToggleCursor: () -> Void
    public var onToggleAutoRecordGames: () -> Void
    public var onSetCameraLayout: (String?, String?) -> Void
    public var onDismiss: () -> Void

    public init(
        snapshot: CompanionStateSnapshot,
        onSelectDisplay: @escaping (String) -> Void,
        onApplyProfile: @escaping (String) -> Void,
        onToggleCursor: @escaping () -> Void = {},
        onToggleAutoRecordGames: @escaping () -> Void = {},
        onSetCameraLayout: @escaping (String?, String?) -> Void = { _, _ in },
        onDismiss: @escaping () -> Void
    ) {
        self.snapshot = snapshot
        self.onSelectDisplay = onSelectDisplay
        self.onApplyProfile = onApplyProfile
        self.onToggleCursor = onToggleCursor
        self.onToggleAutoRecordGames = onToggleAutoRecordGames
        self.onSetCameraLayout = onSetCameraLayout
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(AppColors.textTertiary)
                .frame(width: 40, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 12)

            HStack {
                Text("Capture Setup")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)

                Spacer()

                Button("Done") {
                    onDismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(palette.accentColor)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    displaysSection

                    if snapshot.isCaptureProfilesAvailable || !snapshot.profiles.isEmpty {
                        profilesSection
                    }

                    liveControlsSection

                    if snapshot.isCameraOverlayAvailable {
                        cameraOverlaySection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(palette.cardColor.ignoresSafeArea())
    }

    private var displaysSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Capture Display")

            if snapshot.displays.isEmpty {
                infoCard("No displays reported by your Mac.")
            } else {
                GlassCard(cornerRadius: AppRadii.medium) {
                    VStack(spacing: 0) {
                        ForEach(Array(snapshot.displays.enumerated()), id: \.element.id) { index, display in
                            displayRow(display)
                            if index < snapshot.displays.count - 1 {
                                RowSeparator(startIndent: 46)
                            }
                        }
                    }
                }
            }
        }
    }

    private func displayRow(_ display: CompanionDisplayInfo) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            onSelectDisplay(display.id)
        }) {
            HStack(spacing: 12) {
                Image(systemName: "display")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(display.isActive ? palette.accentColor : AppColors.textSecondary)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(display.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(AppColors.textPrimary)
                        .lineLimit(1)

                    if !display.isConnected {
                        Text("Offline")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.warning)
                    }
                }

                Spacer()

                if display.isActive {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                        Text("Active")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(palette.accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.accentColor.opacity(0.16), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(GlassPressableStyle())
    }

    private var profilesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Capture Profiles")

            if snapshot.profiles.isEmpty {
                infoCard("No capture profiles saved yet. Create profiles in ReplayCap Settings → Profiles on your Mac.")
            } else {
                GlassCard(cornerRadius: AppRadii.medium) {
                    VStack(spacing: 0) {
                        ForEach(Array(snapshot.profiles.enumerated()), id: \.element.id) { index, profile in
                            profileRow(profile)
                            if index < snapshot.profiles.count - 1 {
                                RowSeparator(startIndent: 46)
                            }
                        }
                    }
                }
            }
        }
    }

    private func profileRow(_ profile: CompanionProfileSummary) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            onApplyProfile(profile.id)
        }) {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.stack.badge.play")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(profile.isActive ? palette.accentColor : AppColors.textSecondary)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                        .lineLimit(1)

                    if !profile.summary.isEmpty {
                        Text(profile.summary)
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer()

                if profile.isActive {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                        Text("Active")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(palette.accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.accentColor.opacity(0.16), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(GlassPressableStyle())
    }

    private var liveControlsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Recording Options")

            GlassCard(cornerRadius: AppRadii.medium) {
                VStack(spacing: 0) {
                    Toggle(isOn: Binding(
                        get: { snapshot.showCursorInRecordings },
                        set: { _ in
                            CompanionHaptics.tap()
                            onToggleCursor()
                        }
                    )) {
                        HStack(spacing: 12) {
                            Image(systemName: "cursorarrow")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(snapshot.showCursorInRecordings ? palette.accentColor : AppColors.textSecondary)
                                .frame(width: 22)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Show Mouse Cursor")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(AppColors.textPrimary)
                                Text("Include the pointer in saved clips.")
                                    .font(.system(size: 12))
                                    .foregroundColor(AppColors.textSecondary)
                            }
                        }
                    }
                    .tint(palette.accentColor)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if snapshot.isAutoRecordGamesAvailable {
                        RowSeparator(startIndent: 46)

                        Toggle(isOn: Binding(
                            get: { snapshot.autoRecordGamesEnabled },
                            set: { _ in
                                CompanionHaptics.tap()
                                onToggleAutoRecordGames()
                            }
                        )) {
                            HStack(spacing: 12) {
                                Image(systemName: "gamecontroller.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(snapshot.autoRecordGamesEnabled ? palette.accentColor : AppColors.textSecondary)
                                    .frame(width: 22)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Auto-Record Games")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundColor(AppColors.textPrimary)
                                    Text(HomeControlLabels.autoRecordStatusLabel(snapshot) ?? "Automatically start recording when a game launches.")
                                        .font(.system(size: 12))
                                        .foregroundColor(AppColors.textSecondary)
                                }
                            }
                        }
                        .tint(palette.accentColor)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                }
            }
        }
    }

    private var cameraOverlaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Camera Overlay Layout")

            GlassCard(cornerRadius: AppRadii.medium) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Position")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(AppColors.textSecondary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(CameraCornerOption.allCases) { corner in
                                let selected = snapshot.cameraOverlayPosition == corner.wireValue
                                Button(action: {
                                    CompanionHaptics.tap()
                                    onSetCameraLayout(corner.wireValue, snapshot.cameraOverlaySize)
                                }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: corner.icon)
                                            .font(.system(size: 13, weight: .semibold))
                                        Text(corner.title)
                                            .font(.system(size: 13, weight: .semibold))
                                    }
                                    .foregroundColor(selected ? palette.onAccentColor : AppColors.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(
                                        selected ? AnyShapeStyle(palette.accentFill) : AnyShapeStyle(AppColors.controlPillBackground),
                                        in: RoundedRectangle(cornerRadius: AppRadii.small, style: .continuous)
                                    )
                                }
                                .buttonStyle(GlassPressableStyle())
                            }
                        }
                    }

                    RowSeparator(startIndent: 0)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Size")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(AppColors.textSecondary)

                        HStack(spacing: 8) {
                            ForEach(CameraSizeOption.allCases) { sizeOpt in
                                let selected = snapshot.cameraOverlaySize == sizeOpt.wireValue
                                Button(action: {
                                    CompanionHaptics.tap()
                                    onSetCameraLayout(snapshot.cameraOverlayPosition, sizeOpt.wireValue)
                                }) {
                                    Text(sizeOpt.title)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(selected ? palette.onAccentColor : AppColors.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(
                                            selected ? AnyShapeStyle(palette.accentFill) : AnyShapeStyle(AppColors.controlPillBackground),
                                            in: RoundedRectangle(cornerRadius: AppRadii.small, style: .continuous)
                                        )
                                }
                                .buttonStyle(GlassPressableStyle())
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private func infoCard(_ message: String) -> some View {
        GlassCard(cornerRadius: AppRadii.medium, tint: AppColors.surfaceGlassSubtle) {
            Text(message)
                .font(.system(size: 13))
                .foregroundColor(AppColors.textSecondary)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private enum CameraCornerOption: String, CaseIterable, Identifiable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    var id: String { rawValue }
    var wireValue: String { rawValue }

    var title: String {
        switch self {
        case .topLeft: return "Top Left"
        case .topRight: return "Top Right"
        case .bottomLeft: return "Bottom Left"
        case .bottomRight: return "Bottom Right"
        }
    }

    var icon: String {
        switch self {
        case .topLeft: return "arrow.up.left"
        case .topRight: return "arrow.up.right"
        case .bottomLeft: return "arrow.down.left"
        case .bottomRight: return "arrow.down.right"
        }
    }
}

private enum CameraSizeOption: String, CaseIterable, Identifiable {
    case small
    case medium
    case large

    var id: String { rawValue }
    var wireValue: String { rawValue }

    var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }
}
