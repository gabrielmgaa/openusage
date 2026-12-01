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
    /// Carnival Saturday to Shrove Tuesday, which move with Easter.
    case carnival
    /// 20 to 30 June.
    case saoJoao
    /// 7 September.
    case independence
    /// 20 December to 6 January.
    case christmas
    /// New Year's Eve from 18:00 to 04:00 on 1 January.
    case newYear

    /// When two overlap, New Year's Eve wins, then Christmas, the other dates, and Friday night last.
    static func at(_ date: Date, calendar: Calendar) -> SceneFestivity {
        let parts = calendar.dateComponents([.year, .month, .day, .weekday, .hour], from: date)
        let (month, day, hour) = (parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0)
        if (month == 12 && day == 31 && hour >= 18) || (month == 1 && day == 1 && hour < 4) { return .newYear }
        if (month == 12 && day >= 20) || (month == 1 && day <= 6) { return .christmas }
        if month == 6 && day >= 20 { return .saoJoao }
        if month == 9 && day == 7 { return .independence }
        if let year = parts.year, isCarnival(month: month, day: day, year: year, calendar: calendar) { return .carnival }
        switch parts.weekday {
        case 6 where hour >= 18: return .fridayNight
        case 7 where hour < 2: return .fridayNight
        default: return .none
        }
    }

    /// Carnival runs from the Saturday 50 days before Easter to the Tuesday 47 days before it.
    private static func isCarnival(month: Int, day: Int, year: Int, calendar: Calendar) -> Bool {
        guard month == 2 || month == 3 else { return false }
        let easter = easterSunday(year: year)
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = TimeZone(identifier: "UTC")!
        guard let sunday = gregorian.date(from: DateComponents(year: year, month: easter.month, day: easter.day)),
              let today = gregorian.date(from: DateComponents(year: year, month: month, day: day)),
              let daysBefore = gregorian.dateComponents([.day], from: today, to: sunday).day else { return false }
        return (47...50).contains(daysBefore)
    }

    /// Easter Sunday in the Gregorian calendar (the anonymous Gregorian algorithm).
    static func easterSunday(year: Int) -> (month: Int, day: Int) {
        let a = year % 19, b = year / 100, c = year % 100, d = b / 4, e = b % 4
        let f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31, day = (h + l - 7 * m + 114) % 31 + 1
        return (month, day)
    }
}
