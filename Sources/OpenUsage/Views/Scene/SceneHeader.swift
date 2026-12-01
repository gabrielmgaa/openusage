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
                Text(TimeFormatSetting.current.shortTime(context.date))
                    .font(SceneFonts.font(size: 50, weight: .medium))
                    .monospacedDigit()
                Text(SceneHeaderText(date: context.date, calendar: .current).caption)
                    .font(SceneFonts.font(size: 13, weight: .medium))
                    .opacity(0.92)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 6, y: 1)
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
