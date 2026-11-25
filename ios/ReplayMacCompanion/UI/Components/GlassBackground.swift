import SwiftUI

public struct GlassBackground<Content: View>: View {
    @Environment(\.themePalette) private var palette

    public let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        ZStack {
            palette.canvasColor
                .ignoresSafeArea()

            LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(palette.isLight ? 0.32 : 0.05), location: 0),
                    .init(color: Color.clear, location: 0.5)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            content()
        }
    }
}
