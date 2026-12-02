import Foundation

enum SceneFire: Hashable, Sendable {
    case calm
    case flame(intensity: Double)
    case blaze(intensity: Double)
    case out

    struct Reading: Hashable, Sendable {
        let usedPercent: Int
        let isUsedUp: Bool

        fileprivate var heat: Int { isUsedUp ? 101 : usedPercent }
    }

    init(top: Reading?) {
        guard let top else { self = .calm; return }
        if top.isUsedUp { self = .out; return }
        switch top.usedPercent {
        case ..<80:
            self = .calm
        case ..<95:
            self = .flame(intensity: 0.30 + Double(top.usedPercent - 80) / 14 * 0.32)
        default:
            self = .blaze(intensity: min(1, 0.86 + Double(top.usedPercent - 95) * 0.035))
        }
    }

    init(hottestOf readings: [Reading]) {
        self.init(top: readings.max { $0.heat < $1.heat })
    }

    var intensity: Double {
        switch self {
        case .calm, .out: 0
        case .flame(let intensity), .blaze(let intensity): intensity
        }
    }

    var isAlerting: Bool { self != .calm }

    func showsMenuBarFlame(sceneEnabled: Bool, concealing: Bool) -> Bool {
        sceneEnabled && !concealing && isAlerting
    }
}
