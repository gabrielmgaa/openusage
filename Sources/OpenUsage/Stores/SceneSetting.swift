import Foundation

/// The Baturité scene's settings: whether it shows behind the dashboard (on by default) and how its season is
/// picked (by the month unless fixed). Read through `@AppStorage`, like the other display settings; the
/// toggle and the season picker sit in Settings → Appearance.
enum SceneSetting {
    static let key = "baturiteScene"
    static let fallback = true
    static let seasonKey = "baturiteSceneSeason"
}
