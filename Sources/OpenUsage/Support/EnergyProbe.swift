import Foundation
#if ENERGY_PROBE
import notify
#endif

/// Hooks that `script/measure_energy.sh --auto` uses to measure the scene with nobody at the Mac. They exist only
/// in a build made with `ENERGY_PROBE=1 script/build_and_run.sh`, which keeps the release configuration so the
/// numbers are those of optimized code; every other build, the shipped one included, gets the pass-through
/// versions in the `#else` branch.
enum EnergyProbe {
    #if ENERGY_PROBE
    /// The scene the probe holds fixed so the workload cannot drift while a loop of runs crosses dusk or the usage
    /// behind the fire changes. `heavy`, the default, is a Wednesday night in the rainy season with the fire at full
    /// blaze (stars, fireflies, headlights, five clouds, mist, the fire); `calm-day` is the same Wednesday at two in
    /// the afternoon with no fire. The script picks one through the `energyProbe.scene` default.
    static func sceneNow() -> Date { isCalmDay ? pinnedDay : pinnedNight }

    static func sceneFire(_ liveFire: SceneFire) -> SceneFire { isCalmDay ? .calm : .blaze(intensity: 1) }

    private static var isCalmDay: Bool { UserDefaults.standard.string(forKey: sceneDefaultsKey) == "calm-day" }

    private static let sceneDefaultsKey = "energyProbe.scene"

    private static let pinnedNight = wednesday(hour: 21)
    private static let pinnedDay = wednesday(hour: 14)

    private static func wednesday(hour: Int) -> Date {
        let moment = DateComponents(calendar: .current, year: 2027, month: 3, day: 10, hour: hour)
        guard let date = moment.date else {
            fatalError("energy probe could not build its pinned moment from \(moment)")
        }
        return date
    }

    /// The dev build is signed ad hoc, so every rebuild is a new app to the Keychain and the first read of "Claude
    /// Safe Storage" asks for the login password, a prompt nobody is there to answer. Holding the popups makes
    /// reads that would ask fail as not allowed, as they do on the welcome screen.
    static func holdKeychainPopups() { KeychainAccessGuard.holdPopups() }

    static let openPanelNotification = "com.openusage.energyprobe.panel.open"
    static let closePanelNotification = "com.openusage.energyprobe.panel.close"

    /// Opens or closes the panel when the measuring script posts a Darwin notification (`notifyutil -p`), through
    /// the same handlers the status item and the global shortcut use. Registered for the life of the process.
    @MainActor
    static func startRemoteControl() {
        listen(to: openPanelNotification) { MenuBarPopover.showHandler?() }
        listen(to: closePanelNotification) { MenuBarPopover.dismissHandler?() }
        AppLog.info(.lifecycle, "energy probe build: pinned scene inputs, panel opens and closes on Darwin notifications")
    }

    @MainActor
    private static func listen(to name: String, perform action: @escaping @MainActor @Sendable () -> Void) {
        var token: Int32 = 0
        let status = notify_register_dispatch(name, &token, .main) { _ in
            MainActor.assumeIsolated { action() }
        }
        if status != notifyStatusOK {
            AppLog.error(.lifecycle, "energy probe could not listen to '\(name)': notify status \(status), expected \(notifyStatusOK)")
        }
    }

    /// `NOTIFY_STATUS_OK` is a C macro, which Swift does not import.
    private static let notifyStatusOK: UInt32 = 0
    #else
    static func sceneNow() -> Date { Date() }

    static func sceneFire(_ liveFire: SceneFire) -> SceneFire { liveFire }

    static func holdKeychainPopups() {}

    @MainActor
    static func startRemoteControl() {}
    #endif
}
