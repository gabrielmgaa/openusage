import Foundation

/// Everything the Baturité scene shows at one moment. Built from the Mac's own clock and calendar, so the
/// header's time matches the menu bar's.
struct SceneState: Hashable, Sendable {
    let hour: Double
    let phase: ScenePhase
    let light: SceneLight
    let skyBody: SceneSkyBody
    let season: SceneSeason
    let festivity: SceneFestivity
    let fire: SceneFire

    static func make(now: Date, calendar: Calendar, fire: SceneFire, season setting: SceneSeasonSetting) -> SceneState {
        let hour = SceneTime.hour(of: now, calendar: calendar)
        return SceneState(
            hour: hour,
            phase: ScenePhase(hour: hour),
            light: SceneLight.at(hour: hour),
            skyBody: SceneSkyBody(hour: hour),
            season: SceneSeason.resolve(date: now, calendar: calendar, setting: setting),
            festivity: SceneFestivity.at(now, calendar: calendar),
            fire: fire
        )
    }
}
