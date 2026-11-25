import SwiftUI
import UIKit

public struct AudioMixerBottomSheet: View {
    @Environment(\.themePalette) private var palette

    public var snapshot: CompanionStateSnapshot
    public var audioLevels: CompanionAudioLevelsMessage
    public var onToggleMicrophone: () -> Void
    public var onToggleSystemAudio: () -> Void
    public var onSetMicrophoneVolume: (Double, Bool) -> Void
    public var onSetSystemAudioVolume: (Double, Bool) -> Void
    public var onToggleAppMute: (String) -> Void
    public var onUnmuteAllApps: () -> Void
    public var onSubscribeAudioLevels: () -> Void
    public var onUnsubscribeAudioLevels: () -> Void
    public var onDismiss: () -> Void

    @State private var micSliderValue: Double = 1.0
    @State private var isEditingMic: Bool = false
    @State private var systemSliderValue: Double = 1.0
    @State private var isEditingSystem: Bool = false

    public init(
        snapshot: CompanionStateSnapshot,
        audioLevels: CompanionAudioLevelsMessage = CompanionAudioLevelsMessage(),
        onToggleMicrophone: @escaping () -> Void,
        onToggleSystemAudio: @escaping () -> Void,
        onSetMicrophoneVolume: @escaping (Double, Bool) -> Void,
        onSetSystemAudioVolume: @escaping (Double, Bool) -> Void,
        onToggleAppMute: @escaping (String) -> Void,
        onUnmuteAllApps: @escaping () -> Void,
        onSubscribeAudioLevels: @escaping () -> Void = {},
        onUnsubscribeAudioLevels: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void
    ) {
        self.snapshot = snapshot
        self.audioLevels = audioLevels
        self.onToggleMicrophone = onToggleMicrophone
        self.onToggleSystemAudio = onToggleSystemAudio
        self.onSetMicrophoneVolume = onSetMicrophoneVolume
        self.onSetSystemAudioVolume = onSetSystemAudioVolume
        self.onToggleAppMute = onToggleAppMute
        self.onUnmuteAllApps = onUnmuteAllApps
        self.onSubscribeAudioLevels = onSubscribeAudioLevels
        self.onUnsubscribeAudioLevels = onUnsubscribeAudioLevels
        self.onDismiss = onDismiss
    }

    private var hasMutedApps: Bool {
        snapshot.audioApps.contains(where: \.isMuted)
    }

    private var maxMicGain: Double {
        max(1.0, snapshot.microphoneGainMax)
    }

    public var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(AppColors.textTertiary)
                .frame(width: 40, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 12)

            HStack {
                Text("Audio Mixer")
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
                    volumeSection
                    applicationAudioSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(palette.cardColor.ignoresSafeArea())
        .onAppear {
            micSliderValue = snapshot.microphoneGain
            systemSliderValue = snapshot.systemAudioVolume
            onSubscribeAudioLevels()
        }
        .onDisappear {
            onUnsubscribeAudioLevels()
        }
        .onChange(of: snapshot.microphoneGain) { newValue in
            if !isEditingMic {
                micSliderValue = newValue
            }
        }
        .onChange(of: snapshot.systemAudioVolume) { newValue in
            if !isEditingSystem {
                systemSliderValue = newValue
            }
        }
    }

    private var volumeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Volume Levels")

            GlassCard(cornerRadius: AppRadii.medium) {
                VStack(spacing: 16) {
                    volumeRow(
                        title: "Microphone",
                        icon: (snapshot.isMicrophoneEnabled && !snapshot.isMicrophoneMuted) ? "mic.fill" : "mic.slash.fill",
                        isEnabled: snapshot.isMicrophoneEnabled,
                        isMuted: snapshot.isMicrophoneMuted,
                        value: $micSliderValue,
                        maxValue: maxMicGain,
                        liveLevel: audioLevels.microphone,
                        supportsBoostReset: true,
                        onToggleMute: {
                            CompanionHaptics.tap()
                            onToggleMicrophone()
                        },
                        onResetToUnity: {
                            CompanionHaptics.tap()
                            micSliderValue = 1.0
                            onSetMicrophoneVolume(1.0, true)
                        },
                        onEditingChanged: { editing in
                            isEditingMic = editing
                            if !editing {
                                onSetMicrophoneVolume(micSliderValue, true)
                            }
                        },
                        onValueChange: { val in
                            onSetMicrophoneVolume(val, false)
                        }
                    )

                    RowSeparator(startIndent: 0)

                    volumeRow(
                        title: "System Audio",
                        icon: (snapshot.isSystemAudioEnabled && !snapshot.isSystemAudioMuted) ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        isEnabled: snapshot.isSystemAudioEnabled,
                        isMuted: snapshot.isSystemAudioMuted,
                        value: $systemSliderValue,
                        maxValue: 1.0,
                        liveLevel: audioLevels.systemAudio,
                        supportsBoostReset: false,
                        onToggleMute: {
                            CompanionHaptics.tap()
                            onToggleSystemAudio()
                        },
                        onResetToUnity: {},
                        onEditingChanged: { editing in
                            isEditingSystem = editing
                            if !editing {
                                onSetSystemAudioVolume(systemSliderValue, true)
                            }
                        },
                        onValueChange: { val in
                            onSetSystemAudioVolume(val, false)
                        }
                    )
                }
                .padding(16)
            }
        }
    }

    private func volumeRow(
        title: String,
        icon: String,
        isEnabled: Bool,
        isMuted: Bool,
        value: Binding<Double>,
        maxValue: Double,
        liveLevel: Double,
        supportsBoostReset: Bool,
        onToggleMute: @escaping () -> Void,
        onResetToUnity: @escaping () -> Void,
        onEditingChanged: @escaping (Bool) -> Void,
        onValueChange: @escaping (Double) -> Void
    ) -> some View {
        let isBoosted = isEnabled && value.wrappedValue > 1.005

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(!isEnabled ? AppColors.textSecondary : (isMuted ? AppColors.warning : palette.accentColor))
                    .frame(width: 22)

                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppColors.textPrimary)

                if isBoosted {
                    Text("Boost")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppColors.warning)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(AppColors.warning.opacity(0.16), in: Capsule())
                }

                Spacer()

                Text(isEnabled ? HomeControlLabels.volumePercentageLabel(value.wrappedValue, max: maxValue) : "Off on Mac")
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundColor(isBoosted ? AppColors.warning : AppColors.textSecondary)

                if supportsBoostReset && isBoosted {
                    Button(action: onResetToUnity) {
                        Text("100%")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundColor(palette.accentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(palette.accentColor.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(GlassPressableStyle())
                    .accessibilityLabel("Reset microphone gain to 100 percent")
                }

                Button(action: onToggleMute) {
                    Text(!isEnabled ? "Enable" : (isMuted ? "Unmute" : "Mute"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(!isEnabled ? palette.accentColor : (isMuted ? AppColors.warning : AppColors.textPrimary))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            !isEnabled
                                ? palette.accentColor.opacity(0.16)
                                : (isMuted ? AppColors.warning.opacity(0.18) : AppColors.controlPillBackground),
                            in: Capsule()
                        )
                }
                .buttonStyle(GlassPressableStyle())
            }

            Slider(
                value: Binding(
                    get: { min(max(value.wrappedValue, 0.0), maxValue) },
                    set: { newValue in
                        value.wrappedValue = newValue
                        onValueChange(newValue)
                    }
                ),
                in: 0.0...maxValue,
                step: 0.01,
                onEditingChanged: onEditingChanged
            )
            .tint(isMuted ? AppColors.warning : (isBoosted ? AppColors.warning : palette.accentColor))
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1.0 : 0.45)

            AudioLevelMeterBar(
                level: (isEnabled && !isMuted) ? liveLevel : 0.0,
                isMuted: isMuted || !isEnabled
            )
        }
    }

    private var applicationAudioSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Application Audio") {
                if snapshot.isSystemAudioEnabled && !snapshot.perAppAudioEnabled && hasMutedApps {
                    Button(action: {
                        CompanionHaptics.tap()
                        onUnmuteAllApps()
                    }) {
                        Text("Unmute All")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.accentColor)
                    }
                }
            }

            if !snapshot.isSystemAudioEnabled {
                infoCard("System audio is turned off in ReplayCap on your Mac.")
            } else if snapshot.perAppAudioEnabled {
                infoCard("ReplayCap is set to capture a single selected app in Audio Settings on your Mac.")
            } else if snapshot.audioApps.isEmpty {
                infoCard("No running applications found on your Mac.")
            } else {
                GlassCard(cornerRadius: AppRadii.medium) {
                    VStack(spacing: 0) {
                        ForEach(Array(snapshot.audioApps.enumerated()), id: \.element.id) { index, app in
                            appRow(app)
                            if index < snapshot.audioApps.count - 1 {
                                RowSeparator(startIndent: 46)
                            }
                        }
                    }
                }
            }
        }
    }

    private func appRow(_ app: CompanionAudioApp) -> some View {
        Button(action: {
            CompanionHaptics.tap()
            onToggleAppMute(app.bundleId)
        }) {
            HStack(spacing: 12) {
                appIconView(app)

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(AppColors.textPrimary)
                        .lineLimit(1)

                    if !app.isRunning {
                        Text("Not running")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.textSecondary)
                    }
                }

                Spacer()

                Text(app.isMuted ? "Muted" : "Audible")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(app.isMuted ? AppColors.warning : AppColors.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        (app.isMuted ? AppColors.warning.opacity(0.18) : AppColors.controlPillBackground),
                        in: Capsule()
                    )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(GlassPressableStyle())
    }

    @ViewBuilder
    private func appIconView(_ app: CompanionAudioApp) -> some View {
        if let base64 = app.iconBase64,
           let data = Data(base64Encoded: base64),
           let uiImage = UIImage(data: data) {
            ZStack(alignment: .bottomTrailing) {
                Image(uiImage: uiImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .opacity(app.isMuted ? 0.65 : 1.0)

                if app.isMuted {
                    Image(systemName: "speaker.slash.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(AppColors.warning)
                        .padding(3)
                        .background(palette.cardColor, in: Circle())
                        .offset(x: 4, y: 4)
                }
            }
            .frame(width: 32, height: 32)
        } else {
            Image(systemName: app.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(app.isMuted ? AppColors.warning : palette.accentColor)
                .frame(width: 32, height: 32)
                .background(
                    (app.isMuted ? AppColors.warning.opacity(0.16) : AppColors.controlPillBackground),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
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

private struct AudioLevelMeterBar: View {
    let level: Double
    let isMuted: Bool

    var body: some View {
        let clamped = min(max(level, 0.0), 1.0)

        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColors.trackBackground)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [AppColors.success, AppColors.warning, AppColors.danger],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, geo.size.width * CGFloat(clamped)))
                    .opacity(isMuted ? 0.25 : 0.95)
                    .animation(.easeOut(duration: 0.08), value: clamped)
            }
        }
        .frame(height: 5)
        .accessibilityLabel("Audio level \(Int((clamped * 100).rounded())) percent")
    }
}
