import SwiftUI
import UIKit

/// Semantic colours that adapt automatically between Light and Dark appearance
/// when `ThemeEnvironment` applies `palette.preferredColorScheme`.
public enum AppColors {
    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .light ? light : dark
        })
    }

    public static let accent = Color(red: 10/255, green: 132/255, blue: 255/255) // #0A84FF
    public static let accentSecondary = Color(red: 0/255, green: 113/255, blue: 227/255) // #0071E3
    public static let accentVariant = Color(red: 100/255, green: 210/255, blue: 255/255) // #64D2FF

    public static let danger = dynamic(
        light: UIColor(red: 229/255, green: 57/255, blue: 53/255, alpha: 1),
        dark: UIColor(red: 255/255, green: 69/255, blue: 58/255, alpha: 1)
    )
    public static let dangerContainer = dynamic(
        light: UIColor(red: 229/255, green: 57/255, blue: 53/255, alpha: 0.14),
        dark: UIColor(red: 255/255, green: 69/255, blue: 58/255, alpha: 0.16)
    )

    public static let success = dynamic(
        light: UIColor(red: 36/255, green: 168/255, blue: 68/255, alpha: 1),
        dark: UIColor(red: 48/255, green: 209/255, blue: 88/255, alpha: 1)
    )
    public static let successContainer = dynamic(
        light: UIColor(red: 36/255, green: 168/255, blue: 68/255, alpha: 0.14),
        dark: UIColor(red: 48/255, green: 209/255, blue: 88/255, alpha: 0.16)
    )

    public static let warning = dynamic(
        light: UIColor(red: 217/255, green: 120/255, blue: 0/255, alpha: 1),
        dark: UIColor(red: 255/255, green: 159/255, blue: 10/255, alpha: 1)
    )

    public static let backgroundPrimary = dynamic(
        light: UIColor(red: 242/255, green: 242/255, blue: 247/255, alpha: 1),
        dark: UIColor(red: 17/255, green: 17/255, blue: 19/255, alpha: 1)
    )
    public static let backgroundSecondary = dynamic(
        light: UIColor.white,
        dark: UIColor(red: 28/255, green: 28/255, blue: 30/255, alpha: 1)
    )

    /// Base tint for floating glass panels, layered over the ambient backdrop.
    public static let surfaceGlass = dynamic(
        light: UIColor.white.withAlphaComponent(0.84),
        dark: UIColor.white.withAlphaComponent(0.07)
    )
    /// Quieter fill for controls that sit inside a glass panel.
    public static let surfaceGlassSubtle = dynamic(
        light: UIColor.white.withAlphaComponent(0.62),
        dark: UIColor.white.withAlphaComponent(0.04)
    )
    /// Subtle pill / track fill inside glass cards.
    public static let controlPillBackground = dynamic(
        light: UIColor.black.withAlphaComponent(0.06),
        dark: UIColor.white.withAlphaComponent(0.08)
    )
    /// Progress track background.
    public static let trackBackground = dynamic(
        light: UIColor.black.withAlphaComponent(0.10),
        dark: UIColor.white.withAlphaComponent(0.12)
    )
    /// Near-opaque glass for sheets and dialogs, which float over busy content.
    public static let surfaceElevated = dynamic(
        light: UIColor.white.withAlphaComponent(0.97),
        dark: UIColor(red: 30/255, green: 30/255, blue: 32/255, alpha: 0.95)
    )

    public static let glassBorder = dynamic(
        light: UIColor.black.withAlphaComponent(0.09),
        dark: UIColor.white.withAlphaComponent(0.12)
    )
    public static let glassBorderHighlight = dynamic(
        light: UIColor.black.withAlphaComponent(0.16),
        dark: UIColor.white.withAlphaComponent(0.25)
    )
    public static let separator = dynamic(
        light: UIColor.black.withAlphaComponent(0.09),
        dark: UIColor.white.withAlphaComponent(0.10)
    )

    public static let textPrimary = dynamic(
        light: UIColor(red: 24/255, green: 24/255, blue: 28/255, alpha: 1),
        dark: UIColor(red: 245/255, green: 245/255, blue: 247/255, alpha: 1)
    )
    public static let textSecondary = dynamic(
        light: UIColor(red: 60/255, green: 60/255, blue: 67/255, alpha: 0.72),
        dark: UIColor(red: 235/255, green: 235/255, blue: 245/255, alpha: 0.60)
    )
    public static let textTertiary = dynamic(
        light: UIColor(red: 60/255, green: 60/255, blue: 67/255, alpha: 0.42),
        dark: UIColor(red: 235/255, green: 235/255, blue: 245/255, alpha: 0.30)
    )

    public static let indicatorActive = danger
    public static let indicatorIdle = dynamic(
        light: UIColor(red: 142/255, green: 142/255, blue: 147/255, alpha: 1),
        dark: UIColor(red: 99/255, green: 99/255, blue: 102/255, alpha: 1)
    )
}
