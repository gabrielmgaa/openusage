import Foundation

/// A Gregorian calendar in a fixed time zone and the dates the scene tests read with it.
struct SceneTestCalendar {
    let calendar: Calendar

    init(timeZone: String = "America/Fortaleza") {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone)!
        self.calendar = calendar
    }

    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
}
