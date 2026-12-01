import Foundation

extension SceneFire.Reading {
    /// A bounded metric's reading in whole percents, like its meter; nil without data or a limit.
    init?(_ data: WidgetData) {
        guard data.hasData, let limit = data.limit, limit > 0 else { return nil }
        let remaining = data.remainingFraction
        self.init(usedPercent: Int(((1 - remaining) * 100).rounded()), isUsedUp: remaining <= 0)
    }
}

extension SceneFire {
    /// The fire set by the metrics pinned to the menu bar, the numbers the user keeps an eye on: the most-used
    /// bounded one with data. Nothing pinned, or only unbounded values, means no fire.
    @MainActor
    static func make(pinned groups: [ProviderMetrics], data: (WidgetDescriptor) -> WidgetData) -> SceneFire {
        SceneFire(hottestOf: groups.flatMap(\.metrics).compactMap { SceneFire.Reading(data($0)) })
    }
}
