import Foundation

extension WidgetDataStore {
    /// The scene's fire for the limits on screen, ranked exactly as the menu bar ranks them.
    func sceneFire(in groups: [ProviderMetrics], now: Date) -> SceneFire {
        SceneFire.make(board: PriorityBoard.make(accounts: accounts(in: groups), burningFast: burningFast, now: now))
    }
}
