import Foundation

enum SceneSetting {
    static let key = "baturiteScene"
    static let fallback = true
    static let seasonKey = "baturiteSceneSeason"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? fallback
    }
}
