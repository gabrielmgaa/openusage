import AppKit
import SwiftUI
import XCTest
@testable import OpenUsage

/// While the Baturité scene is on, the usage screen shows it behind a tall header with the time, and its cards
/// turn to dark glass; Accounts and Settings never show it, and turning it off restores the plain usage screen
/// without rebuilding anything.
@MainActor
final class SceneLayoutTests: QuietWindowTestCase {
    private func hosted(screen: PopoverScreen) -> (AppContainer, NSWindow, NSView) {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        addTeardownBlock { @MainActor in NSApplication.shared.setValue(false, forKey: "accessibilityEnhancedUserInterface") }
        let defaults = isolatedDefaults()
        let container = AppContainer.forTesting(accounts: AccountStore(defaults: defaults, vault: InMemoryCredentialVault()), defaults: defaults)
        container.popover.screen = screen
        let view = DashboardView()
            .environment(\.reduceAnimations, true)
            .environment(container)
            .environment(container.layout)
            .environment(container.popover)
            .environment(container.dataStore)
            .environment(container.renaming)
            .environment(UpdaterController())
        let (window, host) = show(view, in: .titled, size: CGSize(width: PanelMetrics.width, height: 600))
        return (container, window, host)
    }

    private func texts(in element: Any) -> [String] {
        guard let node = element as? NSObject else { return [] }
        let text = node.value(forKey: "accessibilityRole") as? String == NSAccessibility.Role.staticText.rawValue
            ? (node.value(forKey: "accessibilityValue") as? String ?? node.value(forKey: "accessibilityLabel") as? String) : nil
        return [text].compactMap { $0 } + (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).flatMap(texts)
    }

    private func showsScene(_ host: NSView) -> Bool {
        texts(in: host).contains { $0.hasSuffix("Baturité") }
    }

    func testTheUsageScreenShowsTheSceneHeaderOnlyWhileTheSceneIsOn() async throws {
        let (container, window, host) = hosted(screen: .dashboard)
        defer { window.close() }
        try await waitUntil { self.showsScene(host) }
        XCTAssertTrue(texts(in: host).contains(DashboardTab.priority.label), "the header lost the Priority segment")

        container.scene.isEnabled = false
        try await waitUntil { !self.showsScene(host) }
        XCTAssertTrue(texts(in: host).contains(DashboardTab.priority.label), "the plain top bar lost the Priority segment")
    }

    func testTurningTheSceneOffRestoresThePlainUsageScreen() async throws {
        let (container, window, host) = hosted(screen: .dashboard)
        defer { window.close() }
        try await waitUntil { self.showsScene(host) }
        let dataStore = container.dataStore

        container.scene.isEnabled = false
        try await waitUntil { !self.showsScene(host) }
        XCTAssertTrue(container.dataStore === dataStore, "turning the scene off rebuilt the data store")
        container.scene.isEnabled = true
        try await waitUntil { self.showsScene(host) }
    }

    func testAccountsAndSettingsNeverShowTheScene() async throws {
        for screen in [PopoverScreen.accounts, .settings] {
            let (_, window, host) = hosted(screen: screen)
            defer { window.close() }
            try await Task.sleep(for: .milliseconds(300))
            XCTAssertFalse(showsScene(host), "\(screen) shows the scene")
        }
    }

    func testCardsTurnToDarkGlassOnlyOverTheScene() throws {
        func render(overScene: Bool) throws -> NSBitmapImageRep {
            let card = Text("Session").padding(20).cardSurface().environment(\.sceneBackdrop, overScene).environment(\.colorScheme, .light)
            let renderer = ImageRenderer(content: card)
            renderer.scale = 1
            return NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
        }
        let plain = try render(overScene: false), glass = try render(overScene: true)
        let (x, y) = (plain.pixelsWide / 2, 3)
        XCTAssertNotEqual(plain.colorAt(x: x, y: y), glass.colorAt(x: x, y: y), "the card looks the same over the scene")
        XCTAssertLessThan(glass.colorAt(x: x, y: y)?.brightnessComponent ?? 1, 0.5, "the glass over the scene is not dark")
    }
}
