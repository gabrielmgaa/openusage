import CoreGraphics
import SwiftUI

/// A provider's own vector mark turned into a pixel grid for the menu bar while the Baturité scene is on, so the
/// strip matches the scene's pixel art without redrawing any logo by hand: the mark is filled at high resolution
/// in the same box and inset the strip uses, and each grid cell lights when the mark covers at least
/// `threshold` of it. One cell per point keeps every logo recognizable at menu bar size.
@MainActor
enum PixelMark {
    /// Share of a cell the mark must cover to light it.
    static let threshold = 0.45
    /// Samples per cell side when measuring coverage.
    private static let samples = 8
    private static var cache: [String: [Bool]] = [:]

    /// Row-major cells of a `side`×`side` grid, true where the mark lights the cell; nil when it can't be drawn.
    static func cells(for providerID: String, mark: ProviderMark, side: Int, inset: CGFloat) -> [Bool]? {
        let key = "\(providerID)-\(side)-\(inset)"
        if let cached = cache[key] { return cached }
        let size = side * samples
        guard let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            AppLog.error(.scene, "could not draw the \(providerID) mark as pixels")
            return nil
        }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        // The mark's path counts down from the top, Core Graphics up from the bottom.
        context.translateBy(x: 0, y: CGFloat(size))
        context.scaleBy(x: 1, y: -1)
        let path = ProviderIconShape(mark: mark, inset: inset).path(in: CGRect(x: 0, y: 0, width: size, height: size))
        context.addPath(path.cgPath)
        context.setFillColor(gray: 0, alpha: 1)
        context.fillPath()
        guard let data = context.data else { return nil }
        let pixels = data.bindMemory(to: UInt8.self, capacity: size * size)
        let bytesPerRow = context.bytesPerRow
        var cells = [Bool](repeating: false, count: side * side)
        for row in 0..<side {
            for column in 0..<side {
                var ink = 0
                for y in row * samples..<(row + 1) * samples {
                    for x in column * samples..<(column + 1) * samples { ink += 255 - Int(pixels[y * bytesPerRow + x]) }
                }
                cells[row * side + column] = Double(ink) / Double(255 * samples * samples) >= threshold
            }
        }
        cache[key] = cells
        return cells
    }
}

/// A pixel mark drawn one point per cell, crisp in the strip's image.
struct PixelMarkView: View {
    let cells: [Bool]
    let side: Int

    var body: some View {
        Canvas { context, _ in
            for index in cells.indices where cells[index] {
                context.fill(Path(CGRect(x: index % side, y: index / side, width: 1, height: 1)), with: .color(.black))
            }
        }
        .frame(width: CGFloat(side), height: CGFloat(side))
    }
}
