import XCTest
@testable import OpenUsage

/// The canvas fills shapes through one pass over its buffer and decides the pixels wholly inside or outside an
/// ellipse from their corners. Both are only faster: the pixels must be exactly those of the plain way, which
/// `ReferenceCanvas` keeps (one array access per pixel, every pixel sampled 4 × 4).
final class PixelCanvasShapeFillTests: XCTestCase {
    private let size = (width: 90, height: 120, scale: 0.5)

    func testRandomEllipsesRectanglesAndPolygonsGiveTheReferencePixels() {
        var canvas = PixelCanvas(width: size.width, height: size.height, scale: size.scale, lift: 30)
        var reference = ReferenceCanvas(width: size.width, height: size.height, scale: size.scale, lift: 30)
        var random = SceneRandom(seed: 41)
        let clipOutTheRightThird: (Int, Int) -> Bool = { px, py in px < 60 || py % 2 == 0 }

        for shape in 0..<400 {
            let color = SceneRGB(hex: UInt32(random.next() * 16_777_215))
            let alpha = shape % 5 == 0 ? 1 : 0.05 + random.next() * 0.95
            let clip: ((Int, Int) -> Bool)? = shape % 4 == 0 ? clipOutTheRightThird : nil
            let (x, y) = (random.next() * 220 - 20, random.next() * 300 - 40)
            switch shape % 3 {
            case 0:
                let (radiusX, radiusY) = (0.2 + random.next() * 34, 0.2 + random.next() * 12)
                canvas.ellipse(x: x, y: y, radiusX: radiusX, radiusY: radiusY, color, alpha: alpha, clip: clip)
                reference.ellipse(x: x, y: y, radiusX: radiusX, radiusY: radiusY, color, alpha: alpha, clip: clip)
            case 1:
                let (width, height) = (random.next() * 30, random.next() * 30)
                canvas.rect(x: x, y: y, width: width, height: height, color, alpha: alpha, clip: clip)
                reference.rect(x: x, y: y, width: width, height: height, color, alpha: alpha, clip: clip)
            default:
                let points = (0..<(3 + Int(random.next() * 5))).map { _ in (x: x + random.next() * 40 - 20, y: y + random.next() * 40 - 20) }
                let hard = shape % 2 == 0
                canvas.polygon(points, color, alpha: alpha, hard: hard, clip: clip)
                reference.polygon(points, color, alpha: alpha, hard: hard, clip: clip)
            }
            if shape % 25 == 24 {
                assertSamePixels(canvas.pixels, reference.pixels, "after shape \(shape)")
            }
        }
    }

    func testEllipsesRightOnAPixelEdgeGiveTheReferencePixels() {
        var canvas = PixelCanvas(width: size.width, height: size.height, scale: size.scale)
        var reference = ReferenceCanvas(width: size.width, height: size.height, scale: size.scale, lift: 0)

        for radius in stride(from: 1.0, through: 24.0, by: 1.0) {
            let color = SceneRGB(hex: 0x3A7BD5)
            canvas.ellipse(x: 40, y: 50, radiusX: radius, radiusY: radius, color, alpha: 0.5)
            reference.ellipse(x: 40, y: 50, radiusX: radius, radiusY: radius, color, alpha: 0.5)
        }

        assertSamePixels(canvas.pixels, reference.pixels, "after the ellipses on pixel edges")
    }

    /// Reports the first differing byte, not both arrays whole.
    private func assertSamePixels(_ pixels: [UInt8], _ expected: [UInt8], _ moment: String) {
        guard let index = pixels.indices.first(where: { pixels[$0] != expected[$0] }) else { return }
        XCTFail("the canvases differ \(moment): byte \(index) is \(pixels[index]), expected \(expected[index])")
    }
}

/// The canvas before the faster fills, kept as the yardstick.
private struct ReferenceCanvas {
    let width: Int
    let height: Int
    let scale: Double
    let lift: Double
    private(set) var pixels: [UInt8]

    init(width: Int, height: Int, scale: Double, lift: Double) {
        (self.width, self.height, self.scale, self.lift) = (width, height, scale, lift)
        pixels = Array(repeating: 0, count: width * height * 4)
    }

    private func pixelX(_ x: Double) -> Double { x * scale }
    private func pixelY(_ y: Double) -> Double { (y + lift) * scale }

    mutating func blend(x: Int, y: Int, _ color: SceneRGB, alpha: Double = 1) {
        guard x >= 0, y >= 0, x < width, y < height, alpha > 0 else { return }
        let i = (y * width + x) * 4
        let a = min(alpha, 1)
        let below = Double(pixels[i + 3]) / 255
        let out = a + below * (1 - a)
        func mix(_ channel: Double, _ old: UInt8) -> UInt8 {
            let top = min(max(channel, 0), 1) * 255
            let mixed = out > 0 ? (top * a + Double(old) * below * (1 - a)) / out : 0
            return UInt8(min(max(mixed.rounded(), 0), 255))
        }
        pixels[i] = mix(color.red, pixels[i])
        pixels[i + 1] = mix(color.green, pixels[i + 1])
        pixels[i + 2] = mix(color.blue, pixels[i + 2])
        pixels[i + 3] = UInt8((out * 255).rounded())
    }

    mutating func rect(x: Double, y: Double, width w: Double, height h: Double, _ color: SceneRGB, alpha: Double = 1,
                       clip: ((Int, Int) -> Bool)? = nil) {
        let x0 = Int(pixelX(x).rounded(.down)), y0 = Int(pixelY(y).rounded(.down))
        let x1 = max(x0 + 1, Int(pixelX(x + w).rounded(.down))), y1 = max(y0 + 1, Int(pixelY(y + h).rounded(.down)))
        let (rows, columns) = ((max(y0, 0), min(y1, height)), (max(x0, 0), min(x1, width)))
        guard rows.0 < rows.1, columns.0 < columns.1 else { return }
        for py in rows.0..<rows.1 {
            for px in columns.0..<columns.1 where clip?(px, py) ?? true {
                blend(x: px, y: py, color, alpha: alpha)
            }
        }
    }

    mutating func ellipse(x cx: Double, y cy: Double, radiusX rx: Double, radiusY ry: Double, _ color: SceneRGB,
                          alpha: Double = 1, clip: ((Int, Int) -> Bool)? = nil) {
        guard rx > 0, ry > 0 else { return }
        let (pcx, pcy, prx, pry) = (pixelX(cx), pixelY(cy), rx * scale, ry * scale)
        let n = 4
        var drew = false
        let rows = (max(Int((pcy - pry).rounded(.down)), 0), min(Int((pcy + pry).rounded(.up)), height - 1))
        let columns = (max(Int((pcx - prx).rounded(.down)), 0), min(Int((pcx + prx).rounded(.up)), width - 1))
        if rows.0 <= rows.1, columns.0 <= columns.1 {
            for py in rows.0...rows.1 {
                for px in columns.0...columns.1 {
                    var inside = 0
                    for sy in 0..<n {
                        let dy = (Double(py) + (Double(sy) + 0.5) / Double(n) - pcy) / pry
                        for sx in 0..<n {
                            let dx = (Double(px) + (Double(sx) + 0.5) / Double(n) - pcx) / prx
                            if dx * dx + dy * dy <= 1 { inside += 1 }
                        }
                    }
                    guard inside > 0, clip?(px, py) ?? true else { continue }
                    blend(x: px, y: py, color, alpha: alpha * Double(inside) / Double(n * n))
                    drew = true
                }
            }
        }
        if !drew {
            let (px, py) = (Int(pcx.rounded(.down)), Int(pcy.rounded(.down)))
            if clip?(px, py) ?? true { blend(x: px, y: py, color, alpha: alpha) }
        }
    }

    mutating func polygon(_ points: [(x: Double, y: Double)], _ color: SceneRGB, alpha: Double = 1, hard: Bool = false,
                          clip: ((Int, Int) -> Bool)? = nil) {
        guard points.count > 2 else { return }
        let scaled = points.map { (pixelX($0.x), pixelY($0.y)) }
        let minY = max(Int(scaled.map(\.1).min()!.rounded(.down)), 0)
        let maxY = min(Int(scaled.map(\.1).max()!.rounded(.up)), height - 1)
        guard minY <= maxY else { return }
        let n = 4
        var coverage = [Double](repeating: 0, count: width)
        for py in minY...maxY {
            for i in coverage.indices { coverage[i] = 0 }
            var touched = (width, -1)
            for sub in 0..<n {
                let sy = Double(py) + (Double(sub) + 0.5) / Double(n)
                var crossings: [Double] = []
                for i in scaled.indices {
                    let (a, b) = (scaled[i], scaled[(i + 1) % scaled.count])
                    if (a.1 <= sy && b.1 > sy) || (b.1 <= sy && a.1 > sy) {
                        crossings.append(a.0 + (sy - a.1) / (b.1 - a.1) * (b.0 - a.0))
                    }
                }
                crossings.sort()
                var k = 0
                while k + 1 < crossings.count {
                    let (start, end) = (max(crossings[k], 0), min(crossings[k + 1], Double(width)))
                    if start < end {
                        let (first, last) = (Int(start.rounded(.down)), min(Int(end.rounded(.up)) - 1, width - 1))
                        for px in first...last {
                            let overlap = min(end, Double(px + 1)) - max(start, Double(px))
                            if overlap > 0 { coverage[px] += overlap / Double(n) }
                        }
                        touched = (min(touched.0, first), max(touched.1, last))
                    }
                    k += 2
                }
            }
            guard touched.0 <= touched.1 else { continue }
            for px in touched.0...touched.1 where coverage[px] > (hard ? 0.5 : 0.001) && (clip?(px, py) ?? true) {
                blend(x: px, y: py, color, alpha: hard ? alpha : alpha * min(coverage[px], 1))
            }
        }
    }
}
