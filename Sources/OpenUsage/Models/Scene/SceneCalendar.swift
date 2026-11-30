import Foundation

/// How Settings picks the season: by the month, or fixed.
enum SceneSeasonSetting: String, CaseIterable, Sendable {
    case automatic
    case rainy
    case dry

    var label: String {
        switch self {
        case .automatic: "Automatic"
        case .rainy: "Rainy"
        case .dry: "Dry"
        }
    }
}

/// Ceará's two seasons. The rains run from January to June; the rest of the year the lower slope of the serra
/// dries to brown while the Atlantic forest on top stays green.
enum SceneSeason: Hashable, Sendable {
    case rainy
    case dry

    static func resolve(date: Date, calendar: Calendar, setting: SceneSeasonSetting) -> SceneSeason {
        switch setting {
        case .rainy: return .rainy
        case .dry: return .dry
        case .automatic: return calendar.component(.month, from: date) <= 6 ? .rainy : .dry
        }
    }
}

/// A date the town celebrates, shown inside the scene.
enum SceneFestivity: Hashable, Sendable {
    case none
    /// From Friday 18:00 to Saturday 02:00.
    case fridayNight
    /// 20 to 30 June.
    case saoJoao
    /// 20 December to 6 January.
    case christmas

    /// When two overlap, Christmas wins, then São João, then Friday night.
    static func at(_ date: Date, calendar: Calendar) -> SceneFestivity {
        let parts = calendar.dateComponents([.month, .day, .weekday, .hour], from: date)
        let (month, day) = (parts.month ?? 0, parts.day ?? 0)
        if (month == 12 && day >= 20) || (month == 1 && day <= 6) { return .christmas }
        if month == 6 && day >= 20 { return .saoJoao }
        let hour = parts.hour ?? 0
        switch parts.weekday {
        case 6 where hour >= 18: return .fridayNight
        case 7 where hour < 2: return .fridayNight
        default: return .none
        }
    }
}
