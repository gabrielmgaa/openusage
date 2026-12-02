import SwiftUI

struct SceneHeader: View {
    static var height: CGFloat { 176 }

    @AppStorage(DensitySetting.key) private var density = DensitySetting.regular

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(TimeFormatSetting.current.shortTime(context.date))
                    .font(.system(size: density.sceneClockPointSize, weight: .light))
                    .tracking(-1)
                    .monospacedDigit()
                Text(SceneHeaderText(date: context.date, calendar: .current).caption)
                    .font(.system(size: density.sceneCaptionPointSize, weight: .semibold))
                    .opacity(0.92)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.3), radius: 8, y: 1)
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .topLeading)
        }
    }
}

extension DensitySetting {
    var sceneClockPointSize: CGFloat { self == .compact ? 46 : 52 }

    var sceneCaptionPointSize: CGFloat { self == .compact ? 12 : 13 }
}
