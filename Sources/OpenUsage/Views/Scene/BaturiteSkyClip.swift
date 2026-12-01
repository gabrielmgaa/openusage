import Foundation

/// Which pixels lie above the serra's ridge, for the shapes of the sky that must not cross it. The ridge is
/// worked out once per pixel column, because it costs far more than a lookup and every clipped pixel asks.
struct BaturiteSkyClip: Sendable {
    private let ridgeHeightAtColumn: [Double]
    private let scale: Double
    private let lift: Double

    init(width: Int, scale: Double, lift: Double) {
        self.scale = scale
        self.lift = lift
        ridgeHeightAtColumn = (0..<width).map { BaturiteGeometry.ridge(Self.sceneX(column: $0, scale: scale)) }
    }

    func isAboveRidge(px: Int, py: Int) -> Bool {
        let ridgeHeight = ridgeHeightAtColumn.indices.contains(px)
            ? ridgeHeightAtColumn[px]
            : BaturiteGeometry.ridge(Self.sceneX(column: px, scale: scale))
        return (Double(py) + 0.5) / scale - lift < ridgeHeight
    }

    private static func sceneX(column: Int, scale: Double) -> Double { (Double(column) + 0.5) / scale }
}
