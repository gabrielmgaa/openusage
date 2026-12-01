import Foundation

/// The wildfire on the serra's dry slope, set by the most-used limit pinned to the menu bar.
enum SceneFire: Hashable, Sendable {
    case calm
    /// 80% to 94% used: a small fire on the slope.
    case flame(intensity: Double)
    /// 95% used and over: the fire runs up the slope.
    case blaze(intensity: Double)
    /// Used up: the fire is out and the burnt slope stays, smoking.
    case out

    /// The top limit's share used, in whole percents like the meters, and whether it is used up.
    struct Reading: Hashable, Sendable {
        let usedPercent: Int
        let isUsedUp: Bool

        /// Used up outranks any share used.
        fileprivate var heat: Int { isUsedUp ? 101 : usedPercent }
    }

    /// No top limit means no fire. The intensity climbs through each band along the prototype's curve.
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

    /// The hottest of several limits sets the fire: a used-up one first, then the most used.
    init(hottestOf readings: [Reading]) {
        self.init(top: readings.max { $0.heat < $1.heat })
    }

    /// How hard the fire burns, from 0 (calm or out) to 1.
    var intensity: Double {
        switch self {
        case .calm, .out: 0
        case .flame(let intensity), .blaze(let intensity): intensity
        }
    }

    /// Whether the menu bar shows its flame: from 80% used, and while the fire is out.
    var isAlerting: Bool { self != .calm }

    /// The menu bar's flame shows only with the scene on, and never while usage is hidden for screen sharing.
    func showsMenuBarFlame(sceneEnabled: Bool, concealing: Bool) -> Bool {
        sceneEnabled && !concealing && isAlerting
    }
}
