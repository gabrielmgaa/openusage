import Foundation

extension SceneFire.Reading {
    init?(_ data: WidgetData) {
        guard data.hasData, let limit = data.limit, limit > 0 else { return nil }
        let remaining = data.remainingFraction
        self.init(usedPercent: Int(((1 - remaining) * 100).rounded()), isUsedUp: remaining <= 0)
    }
}

extension SceneFire {
    @MainActor
    static func make(pinned groups: [ProviderMetrics], data: (WidgetDescriptor) -> WidgetData) -> SceneFire {
        SceneFire(hottestOf: groups.flatMap(\.metrics).compactMap { SceneFire.Reading(data($0)) })
    }
}
