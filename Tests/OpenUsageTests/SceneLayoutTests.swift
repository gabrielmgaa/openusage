import AppKit
import SwiftUI
import XCTest
@testable import OpenUsage

/// While the Baturité scene is on, the usage screen shows it behind a tall header with the time, the page still
/// scrolls in its own scroll view below the header, and its cards turn to dark glass; Accounts and Settings never show it, and turning it off restores the plain usage screen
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

    /// Every label and value in the accessibility tree. Some AppKit proxies (the search field's buttons) don't
    /// answer every accessibility key, so each key is read only where the element has it.
    private func labels(in element: Any) -> [String] {
        guard let node = element as? NSObject else { return [] }
        func read(_ key: String) -> Any? { node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil }
        let own = [read("accessibilityLabel"), read("accessibilityValue")].compactMap { $0 as? String }
        return own + ((read("accessibilityChildren") as? [Any]) ?? []).flatMap(labels)
    }

    private func showsScene(_ host: NSView) -> Bool {
        labels(in: host).contains { $0.hasSuffix("Baturité") }
    }

    func testTheUsageScreenShowsTheSceneHeaderOnlyWhileTheSceneIsOn() async throws {
        let (container, window, host) = hosted(screen: .dashboard)
        defer { window.close() }
        try await waitUntil { self.showsScene(host) }
        XCTAssertTrue(labels(in: host).contains(DashboardTab.priority.label), "the header lost the Priority segment")
        XCTAssertFalse(scrollViews(in: host).isEmpty, "the page over the scene lost its scroll view")

        container.scene.isEnabled = false
        try await waitUntil { !self.showsScene(host) }
        XCTAssertTrue(labels(in: host).contains(DashboardTab.priority.label), "the plain top bar lost the Priority segment")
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
            // The usage screen turns dark over the scene, so the glass is checked as it is drawn there.
            let card = Text("Session").padding(20).cardSurface().environment(\.sceneBackdrop, overScene)
                .environment(\.colorScheme, overScene ? .dark : .light)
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
