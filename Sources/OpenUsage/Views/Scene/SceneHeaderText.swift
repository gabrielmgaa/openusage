import Foundation

/// The header's caption under the clock: the part of the day, the town's date when there is one, and the town.
/// The scene is local, so it reads in Portuguese.
struct SceneHeaderText: Equatable, Sendable {
    let caption: String

    init(phase: ScenePhase, festivity: SceneFestivity) {
        let date: String? = switch festivity {
        case .none: nil
        case .fridayNight: "Sexta"
        case .saoJoao: "São João"
        case .christmas: "Natal"
        case .carnival: "Carnaval"
        case .independence: "7 de Setembro"
        case .newYear: "Ano Novo"
        }
        caption = ([phase.label] + [date].compactMap { $0 } + ["Baturité"]).joined(separator: " · ")
    }

    init(date: Date, calendar: Calendar) {
        self.init(phase: ScenePhase(date: date, calendar: calendar), festivity: SceneFestivity.at(date, calendar: calendar))
    }
}
