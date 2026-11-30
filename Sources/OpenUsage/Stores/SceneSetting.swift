import Foundation
import Observation

/// The Baturité scene's settings: whether it shows behind the usage screen (on by default) and how its season is
/// picked (by the month unless fixed).
@MainActor
@Observable
final class SceneSetting {
    static let isEnabledKey = "baturiteScene"
    static let seasonKey = "baturiteSceneSeason"

    var isEnabled: Bool {
        didSet {
            guard isEnabled != oldValue else { return }
            defaults.set(isEnabled, forKey: Self.isEnabledKey)
        }
    }

    var season: SceneSeasonSetting {
        didSet {
            guard season != oldValue else { return }
            defaults.set(season.rawValue, forKey: Self.seasonKey)
        }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: Self.isEnabledKey, default: true)
        season = defaults.enumValue(forKey: Self.seasonKey, default: .automatic)
    }
}
