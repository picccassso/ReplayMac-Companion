import SwiftUI

private struct TutorialHighlight: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
}

private struct TutorialPage: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let highlights: [TutorialHighlight]
}

private let tutorialPages: [TutorialPage] = [
    TutorialPage(
        title: "ReplayCap, from your phone",
        subtitle: "A remote for ReplayCap on your Mac. Save clips, tune audio and manage captures without leaving your game.",
        highlights: [
            TutorialHighlight(icon: "arrow.down.circle.fill", title: "Quick-Save presets", detail: "Tap Save Replay, or long-press and use 15s / 60s presets to grab the exact moment."),
            TutorialHighlight(icon: "gauge.with.needle.fill", title: "Live status & warnings", detail: "Buffer progress, memory use, auto-record game state and Mac health alerts.")
        ]
    ),
    TutorialPage(
        title: "Connecting & QR Pairing",
        subtitle: "Turn on Companion Server in ReplayCap’s settings first.",
        highlights: [
            TutorialHighlight(icon: "qrcode.viewfinder", title: "Scan QR Code", detail: "Scan the QR code in ReplayCap’s Companion settings for instant pairing."),
            TutorialHighlight(icon: "wifi", title: "Wi-Fi or Manual IP", detail: "Your Mac appears automatically on the same Wi-Fi, or enter its IP manually.")
        ]
    ),
    TutorialPage(
        title: "Audio Mixer & Capture Setup",
        subtitle: "Full studio controls right from your phone.",
        highlights: [
            TutorialHighlight(icon: "slider.horizontal.3", title: "Audio Mixer & live meters", detail: "Watch real-time mic & system levels, boost mic gain up to 400%, and mute individual apps."),
            TutorialHighlight(icon: "display", title: "Capture Setup", detail: "Switch displays, apply profiles, toggle cursor visibility, camera layout and auto-record games.")
        ]
    ),
    TutorialPage(
        title: "Clips & Enhanced Deck Mode",
        subtitle: "Review clips and keep your phone docked beside you.",
        highlights: [
            TutorialHighlight(icon: "play.rectangle.fill", title: "Clip preview, share & tagging", detail: "Stream clips in-app, save or share MP4s, favourite, rename, tag and add notes."),
            TutorialHighlight(icon: "lightbulb.fill", title: "Enhanced Deck Mode", detail: "Tap the bulb on Home for large customizable tiles, Push-to-Mute, OLED auto-dim and volume-button save.")
        ]
    )
]

public struct OnboardingDialog: View {
    @Environment(\.themePalette) private var palette

    public var onDismiss: () -> Void

    @State private var currentPage: Int = 0

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }

            VStack(spacing: 16) {
                // Top bar with page count and close button
                HStack {
                    Text("\(currentPage + 1) of \(tutorialPages.count)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColors.textTertiary)
                        .padding(.leading, 4)

                    Spacer()

                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(AppColors.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(AppColors.surfaceGlass))
                    }
                    .buttonStyle(GlassPressableStyle())
                }

                // TabView carousel
                TabView(selection: $currentPage) {
                    ForEach(0..<tutorialPages.count, id: \.self) { index in
                        TutorialPageView(page: tutorialPages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .frame(minHeight: 280)

                AppInfoFooter(showsRequirement: false)

                // Bottom dots and buttons
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(0..<tutorialPages.count, id: \.self) { index in
                            Capsule()
                                .fill(index == currentPage ? AppColors.textPrimary : AppColors.textTertiary)
                                .frame(width: index == currentPage ? 20 : 7, height: 7)
                                .animation(.spring(response: 0.3), value: currentPage)
                        }
                    }

                    Spacer()

                    if currentPage < tutorialPages.count - 1 {
                        Button(action: onDismiss) {
                            Text("Skip")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(AppColors.textSecondary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(GlassPressableStyle())

                        AccentButton(text: "Next") {
                            withAnimation {
                                currentPage += 1
                            }
                        }
                    } else {
                        AccentButton(text: "Done") {
                            onDismiss()
                        }
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: 500)
            .glass(cornerRadius: 24, tint: palette.elevatedSurface)
            .padding(.horizontal, 20)
        }
    }
}

private struct TutorialPageView: View {
    @Environment(\.themePalette) private var palette

    let page: TutorialPage

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(page.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)

                Text(page.subtitle)
                    .font(.system(size: 14))
                    .foregroundColor(AppColors.textSecondary)
            }
            .padding(.top, 4)

            VStack(spacing: 14) {
                ForEach(page.highlights) { highlight in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: highlight.icon)
                            .font(.system(size: 20))
                            .foregroundColor(palette.accentColor)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(highlight.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppColors.textPrimary)

                            Text(highlight.detail)
                                .font(.system(size: 13))
                                .foregroundColor(AppColors.textSecondary)
                        }

                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.top, 4)

            Spacer()
        }
    }
}
