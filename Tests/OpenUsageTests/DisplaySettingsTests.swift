import AppKit
import SwiftUI
import XCTest
@testable import OpenUsage

@MainActor
final class DisplaySettingsTests: QuietWindowTestCase {
    func testPriorityIconsLeadsTheDisplayTab() async throws {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { NSApplication.shared.setValue(false, forKey: "accessibilityEnhancedUserInterface") }
        let defaults = isolatedDefaults()
        let container = AppContainer.forTesting(accounts: AccountStore(defaults: defaults, vault: InMemoryCredentialVault()), defaults: defaults)
        container.popover.screen = .settings
        container.popover.settingsTab = .display
        let settings = SettingsScreen()
            .defaultAppStorage(defaults)
            .environment(container)
            .environment(container.layout)
            .environment(container.popover)
            .environment(container.dataStore)
            .environment(UpdaterController())
        let (window, host) = show(settings, size: CGSize(width: PanelMetrics.width, height: 900))
        defer { window.close() }
        func headingsAndPickers(in element: Any) -> [String] {
            guard let node = element as? NSObject else { return [] }
            let entry: String? = switch node.value(forKey: "accessibilityRole") as? String {
            case "AXHeading": node.value(forKey: "accessibilityLabel") as? String
            case NSAccessibility.Role.popUpButton.rawValue: node.value(forKey: "accessibilityValue") as? String
            default: nil
            }
            return [entry].compactMap { $0 } + (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).flatMap(headingsAndPickers)
        }
        try await waitUntil { headingsAndPickers(in: host).count >= 7 }
        XCTAssertEqual(headingsAndPickers(in: host).prefix(7),
                       ["Priority Icons", container.dataStore.menuBarLimit.label, "Priority Limits", "30% left", "10% left",
                        "Appearance", AppearanceSetting.system.label],
                       "Priority Icons and its picker, Priority Limits' Warning and Critical, then Appearance and its Theme picker")

        func texts(in element: Any) -> [String] {
            guard let node = element as? NSObject else { return [] }
            let text = node.value(forKey: "accessibilityRole") as? String == NSAccessibility.Role.staticText.rawValue
                ? (node.value(forKey: "accessibilityValue") as? String ?? node.value(forKey: "accessibilityLabel") as? String) : nil
            return [text].compactMap { $0 } + (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).flatMap(texts)
        }
        let subtitles = ["Turns a limit orange", "Turns a limit red", "Will run out before it resets"]
        try await waitUntil { Set(subtitles).isSubset(of: texts(in: host)) }
        XCTAssertEqual(texts(in: host).filter(subtitles.contains), subtitles, "each Priority Limits row says what it does under its title")
    }

    func testTheSceneSectionFollowsAppearanceWithItsSeasonPicker() async throws {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { NSApplication.shared.setValue(false, forKey: "accessibilityEnhancedUserInterface") }
        let defaults = isolatedDefaults()
        let container = AppContainer.forTesting(accounts: AccountStore(defaults: defaults, vault: InMemoryCredentialVault()), defaults: defaults)
        container.popover.screen = .settings
        container.popover.settingsTab = .display
        let (window, host) = show(settingsScreen(container, defaults), size: CGSize(width: PanelMetrics.width, height: 1200))
        defer { window.close() }

        try await waitUntil { self.headings(in: host).contains("Scene") }
        let headings = headings(in: host)
        let (appearance, scene, usage) = (headings.firstIndex(of: "Appearance"), headings.firstIndex(of: "Scene"), headings.firstIndex(of: "Usage"))
        XCTAssertNotNil(appearance)
        XCTAssertNotNil(usage)
        XCTAssertTrue(appearance! < scene! && scene! < usage!, "Scene sits between Appearance and Usage: \(headings)")
        XCTAssertTrue(pickerValues(in: host).contains(SceneSeasonSetting.automatic.label), "the Season picker does not read Automatic")
    }

    func testTheSeasonPickerIsDisabledWhileTheSceneIsOff() async throws {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { NSApplication.shared.setValue(false, forKey: "accessibilityEnhancedUserInterface") }
        let defaults = isolatedDefaults()
        let container = AppContainer.forTesting(accounts: AccountStore(defaults: defaults, vault: InMemoryCredentialVault()), defaults: defaults)
        container.popover.screen = .settings
        container.popover.settingsTab = .display
        let (window, host) = show(settingsScreen(container, defaults), size: CGSize(width: PanelMetrics.width, height: 1200))
        defer { window.close() }

        try await waitUntil { self.seasonPicker(in: host) != nil }
        XCTAssertEqual(seasonPicker(in: host)?.value(forKey: "accessibilityEnabled") as? Bool, true, "Season is disabled with the scene on")
        container.scene.isEnabled = false
        try await waitUntil { self.seasonPicker(in: host)?.value(forKey: "accessibilityEnabled") as? Bool == false }
    }

    private func settingsScreen(_ container: AppContainer, _ defaults: UserDefaults) -> some View {
        SettingsScreen()
            .defaultAppStorage(defaults)
            .environment(container)
            .environment(container.layout)
            .environment(container.popover)
            .environment(container.dataStore)
            .environment(UpdaterController())
    }

    private func headings(in element: Any) -> [String] {
        guard let node = element as? NSObject else { return [] }
        let heading = node.value(forKey: "accessibilityRole") as? String == "AXHeading" ? node.value(forKey: "accessibilityLabel") as? String : nil
        return [heading].compactMap { $0 } + (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).flatMap(headings)
    }

    private func pickerValues(in element: Any) -> [String] {
        guard let node = element as? NSObject else { return [] }
        let value = node.value(forKey: "accessibilityRole") as? String == NSAccessibility.Role.popUpButton.rawValue
            ? node.value(forKey: "accessibilityValue") as? String : nil
        return [value].compactMap { $0 } + (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).flatMap(pickerValues)
    }

    private func seasonPicker(in element: Any) -> NSObject? {
        guard let node = element as? NSObject else { return nil }
        if node.value(forKey: "accessibilityRole") as? String == NSAccessibility.Role.popUpButton.rawValue,
           SceneSeasonSetting.allCases.map(\.label).contains(node.value(forKey: "accessibilityValue") as? String ?? "") {
            return node
        }
        return (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).lazy.compactMap(seasonPicker).first
    }
}
