import SwiftUI

struct SceneHeader: View {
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
            .shadow(color: .black.opacity(0.3), radius: 8, y: 1)
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .topLeading)
        }
    }
}
