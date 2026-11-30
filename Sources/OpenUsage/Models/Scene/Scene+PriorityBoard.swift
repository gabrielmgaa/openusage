import Foundation

extension SceneFire {
    /// The fire for the board's first limit, the same one the menu bar leads with: the first running out, or
    /// the first used up when nothing is running out.
    static func make(board: PriorityBoard) -> SceneFire {
        SceneFire(top: (board.attention.first ?? board.usedUp.first).map(Reading.init))
    }
}

extension SceneFire.Reading {
    init(_ item: PriorityItem) {
        let isUsedUp = switch item.reason {
        case .usedUp, .emptyBalance: true
        case .low, .burningFast: false
        }
        self.init(usedPercent: Int(((1 - item.data.remainingFraction) * 100).rounded()), isUsedUp: isUsedUp)
    }
}

extension SceneState {
    static func make(now: Date, calendar: Calendar, board: PriorityBoard, season setting: SceneSeasonSetting) -> SceneState {
        make(now: now, calendar: calendar, fire: SceneFire.make(board: board), season: setting)
    }
}
