import XCTest
@testable import OpenUsage

/// The scene's randomness is seeded: the same seed lays out the same trees, houses and roofs on every launch.
final class SceneNoiseTests: XCTestCase {
    func testTheSameSeedDrawsTheSameScene() {
        var first = SceneRandom(seed: 12), second = SceneRandom(seed: 12), other = SceneRandom(seed: 13)
        let (a, b, c) = ((0..<50).map { _ in first.next() }, (0..<50).map { _ in second.next() }, (0..<50).map { _ in other.next() })

        XCTAssertEqual(a, b, "the same seed gave two sequences")
        XCTAssertNotEqual(a, c, "two seeds gave one sequence")
        XCTAssertTrue(a.allSatisfy { (0..<1).contains($0) }, "a number fell outside 0..<1")
        XCTAssertEqual(BaturiteGeometry.crowns.map(\.x), BaturiteGeometry.crowns.map(\.x), "the serra's trees moved between reads")
    }

    func testValueNoiseIsSmoothAndRepeatable() {
        let samples = stride(from: 0.0, to: 20, by: 0.37).map { SceneNoise.value($0, 3) }

        XCTAssertEqual(samples, stride(from: 0.0, to: 20, by: 0.37).map { SceneNoise.value($0, 3) })
        XCTAssertTrue(samples.allSatisfy { (0..<1).contains($0) })
        XCTAssertLessThan(abs(SceneNoise.value(5.0, 3) - SceneNoise.value(5.01, 3)), 0.05, "nearby points jumped apart")
    }
}
