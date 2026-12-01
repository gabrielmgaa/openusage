import SwiftUI

/// The usage screen's top bar while the Baturité scene is on: the Priority / All Usage segments on top, then the
/// time and the part of the day on the open sky, like a weather widget, with the serra below.
struct SceneHeader<Segments: View>: View {
    static var height: CGFloat { 220 }

    @ViewBuilder let segments: Segments

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 2) {
                segments
                    .padding(.bottom, 8)
                // The system font, as everywhere else in the app: light and tightly tracked at display size, like
                // the Weather app's temperature; the caption one weight up so it holds over a changing sky.
                VStack(alignment: .leading, spacing: 0) {
                    Text(TimeFormatSetting.current.shortTime(context.date))
                        .font(.system(size: 52, weight: .light))
                        .tracking(-1)
                        .monospacedDigit()
                    Text(SceneHeaderText(date: context.date, calendar: .current).caption)
                        .font(.system(size: 13, weight: .semibold))
                        .opacity(0.92)
                }
                .foregroundStyle(.white)
                // A soft shadow on the type alone, not a scrim: legible over a noon sky without boxing it in.
                .shadow(color: .black.opacity(0.3), radius: 8, y: 1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PanelMetrics.margin)
            .padding(.top, PanelMetrics.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: Self.height, alignment: .top)
        }
    }
}

extension EnvironmentValues {
    /// The usage screen is drawn over the Baturité scene: bars stay clear and cards turn to dark glass.
    @Entry var sceneBackdrop = false
}
