import Foundation

/// A small RGBA bitmap the scene is drawn into. Rectangles snap to whole pixels, which keeps windows and roofs
/// crisp; round and slanted shapes blend their edge pixels by how much of each they cover, as the approved
/// prototype's canvas did, so the serra and the domes don't step. Shapes are given in the scene's logical
/// points (372 wide): `scale` maps them to pixels and `lift` pushes the whole scene down, leaving sky above it.
struct PixelCanvas: Equatable, Sendable {
    let width: Int
    let height: Int
    let scale: Double
    let lift: Double
    /// Straight (not premultiplied) RGBA, row by row from the top.
    private(set) var pixels: [UInt8]

    /// Edge pixels are sampled on a grid this many samples across.
    private static let samples = 4

    init(width: Int, height: Int, scale: Double, lift: Double = 0) {
        self.width = width
        self.height = height
        self.scale = scale
        self.lift = lift
        pixels = Array(repeating: 0, count: width * height * 4)
    }

    /// The scene's logical height below its top, for this canvas.
    var logicalHeight: Double { Double(height) / scale - lift }

    /// The scene point at a pixel's center.
    func point(px: Int, py: Int) -> (x: Double, y: Double) {
        ((Double(px) + 0.5) / scale, (Double(py) + 0.5) / scale - lift)
    }

    /// A moving shape's position rounded to whole pixels, so it steps one pixel at a time instead of its edge
    /// shimmering through partial coverage every frame.
    func snapped(x: Double, y: Double) -> (x: Double, y: Double) {
        ((x * scale).rounded() / scale, ((y + lift) * scale).rounded() / scale - lift)
    }

    private func pixelX(_ x: Double) -> Double { x * scale }
    private func pixelY(_ y: Double) -> Double { (y + lift) * scale }

    /// A pixel's color and alpha, each 0...255.
    func rgba(x: Int, y: Int) -> (red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) {
        let i = (y * width + x) * 4
        return (pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3])
    }

    mutating func blend(x: Int, y: Int, _ color: SceneRGB, alpha: Double = 1) {
        guard x >= 0, y >= 0, x < width, y < height, alpha > 0 else { return }
        let i = (y * width + x) * 4
        let a = min(alpha, 1)
        let below = Double(pixels[i + 3]) / 255
        let out = a + below * (1 - a)
        // No array per pixel: this runs for every pixel of every frame.
        func mix(_ channel: Double, _ old: UInt8) -> UInt8 {
            let top = min(max(channel, 0), 1) * 255
            let mixed = out > 0 ? (top * a + Double(old) * below * (1 - a)) / out : 0
            return UInt8(min(max(mixed.rounded(), 0), 255))
        }
        pixels.withUnsafeMutableBufferPointer { p in
            p[i] = mix(color.red, p[i])
            p[i + 1] = mix(color.green, p[i + 1])
            p[i + 2] = mix(color.blue, p[i + 2])
            p[i + 3] = UInt8((out * 255).rounded())
        }
    }

    /// Fills the whole canvas, the lifted sky included.
    mutating func fill(_ color: SceneRGB) {
        rect(x: 0, y: -lift, width: Double(width) / scale, height: Double(height) / scale, color)
    }

    /// A rectangle in logical points. A sliver thinner than a pixel still draws one pixel.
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

    mutating func circle(x cx: Double, y cy: Double, radius r: Double, _ color: SceneRGB, alpha: Double = 1,
                         clip: ((Int, Int) -> Bool)? = nil) {
        ellipse(x: cx, y: cy, radiusX: r, radiusY: r, color, alpha: alpha, clip: clip)
    }

    mutating func ellipse(x cx: Double, y cy: Double, radiusX rx: Double, radiusY ry: Double, _ color: SceneRGB,
                          alpha: Double = 1, clip: ((Int, Int) -> Bool)? = nil) {
        guard rx > 0, ry > 0 else { return }
        let (pcx, pcy, prx, pry) = (pixelX(cx), pixelY(cy), rx * scale, ry * scale)
        let n = Self.samples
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
        // A shape smaller than a pixel still marks its pixel, so far stars and windows never vanish.
        if !drew {
            let (px, py) = (Int(pcx.rounded(.down)), Int(pcy.rounded(.down)))
            if clip?(px, py) ?? true { blend(x: px, y: py, color, alpha: alpha) }
        }
    }

    /// A closed polygon in logical points, filled even-odd, its edge pixels blended by coverage. A `hard` polygon
    /// takes each pixel at least half covered and drops the rest, for small sprites such as flames that would
    /// otherwise be all soft edge.
    mutating func polygon(_ points: [(x: Double, y: Double)], _ color: SceneRGB, alpha: Double = 1, hard: Bool = false,
                          clip: ((Int, Int) -> Bool)? = nil) {
        guard points.count > 2 else { return }
        let scaled = points.map { (pixelX($0.x), pixelY($0.y)) }
        let minY = max(Int(scaled.map(\.1).min()!.rounded(.down)), 0)
        let maxY = min(Int(scaled.map(\.1).max()!.rounded(.up)), height - 1)
        guard minY <= maxY else { return }
        let n = Self.samples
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

    /// Wipes the canvas to transparent, so a frame's buffer can be drawn into again.
    mutating func clear() {
        pixels.withUnsafeMutableBufferPointer { $0.update(repeating: 0) }
    }

    /// Premultiplied RGBA, the layout `CGImage` wants, made in one pass over the pixels.
    func premultipliedData() -> Data {
        // Integer math, and transparent pixels are left as the zeros the data starts with: the moving layers are mostly
        // empty, and this runs for them every frame.
        var data = Data(count: pixels.count)
        data.withUnsafeMutableBytes { rawOutput in
            let output = rawOutput.bindMemory(to: UInt8.self)
            pixels.withUnsafeBufferPointer { input in
                for i in stride(from: 0, to: input.count, by: 4) {
                    let alpha = UInt32(input[i + 3])
                    switch alpha {
                    case 0:
                        break
                    case 255:
                        (output[i], output[i + 1], output[i + 2], output[i + 3]) = (input[i], input[i + 1], input[i + 2], 255)
                    default:
                        for channel in 0..<3 { output[i + channel] = UInt8((UInt32(input[i + channel]) * alpha + 127) / 255) }
                        output[i + 3] = input[i + 3]
                    }
                }
            }
        }
        return data
    }
}
