import SwiftUI

/// The top of the dashboard while the Baturité scene is on: the time and the part of the day on open sky, with
/// the serra and the Matriz showing below it before the first card. It sits in the scroll, so it scrolls
/// away with the cards. System type, as everywhere in the app: light and tightly tracked at display size, the
/// caption one weight up so it holds over a changing sky.
struct SceneHeader: View {
    /// Tall enough that the first card starts at the town, below the serra and the Matriz's towers.
    static var height: CGFloat { 176 }

    var body: some View {
        TimelineView(.everyMinute) { context in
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
            // A soft shadow on the type, not a scrim: legible over a noon sky without boxing it in.
            .shadow(color: .black.opacity(0.3), radius: 8, y: 1)
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .topLeading)
        }
    }
}
