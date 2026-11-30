import Foundation

/// A small RGBA bitmap the scene is drawn into, one pixel at a time and never smoothed: a shape covers a pixel
/// when the pixel's center falls inside it, which is what keeps pixel art crisp. Shapes are given in the
/// scene's logical points (372 wide) and `scale` maps them to pixels.
struct PixelCanvas: Equatable, Sendable {
    let width: Int
    let height: Int
    let scale: Double
    /// Straight (not premultiplied) RGBA, row by row from the top.
    private(set) var pixels: [UInt8]

    init(width: Int, height: Int, scale: Double) {
        self.width = width
        self.height = height
        self.scale = scale
        pixels = Array(repeating: 0, count: width * height * 4)
    }

    /// The scene's logical height for this canvas.
    var logicalHeight: Double { Double(height) / scale }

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
        let channels = [color.red, color.green, color.blue]
        for c in 0..<3 {
            let top = min(max(channels[c], 0), 1) * 255
            let mixed = out > 0 ? (top * a + Double(pixels[i + c]) * below * (1 - a)) / out : 0
            pixels[i + c] = UInt8(min(max(mixed.rounded(), 0), 255))
        }
        pixels[i + 3] = UInt8((out * 255).rounded())
    }

    /// Fills the canvas, for the sky.
    mutating func fill(_ color: SceneRGB) {
        rect(x: 0, y: 0, width: Double(width) / scale, height: logicalHeight, color)
    }

    /// A rectangle in logical points. A sliver thinner than a pixel still draws one pixel.
    mutating func rect(x: Double, y: Double, width w: Double, height h: Double, _ color: SceneRGB, alpha: Double = 1,
                       clip: ((Int, Int) -> Bool)? = nil) {
        let x0 = Int((x * scale).rounded(.down)), y0 = Int((y * scale).rounded(.down))
        let x1 = max(x0 + 1, Int(((x + w) * scale).rounded(.down))), y1 = max(y0 + 1, Int(((y + h) * scale).rounded(.down)))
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
        let px0 = Int(((cx - rx) * scale).rounded(.down)), px1 = Int(((cx + rx) * scale).rounded(.up))
        let py0 = Int(((cy - ry) * scale).rounded(.down)), py1 = Int(((cy + ry) * scale).rounded(.up))
        var drew = false
        let (rows, columns) = ((max(py0, 0), min(py1, height - 1)), (max(px0, 0), min(px1, width - 1)))
        guard rows.0 <= rows.1, columns.0 <= columns.1 else { return }
        for py in rows.0...rows.1 {
            for px in columns.0...columns.1 {
                let dx = ((Double(px) + 0.5) / scale - cx) / rx, dy = ((Double(py) + 0.5) / scale - cy) / ry
                guard dx * dx + dy * dy <= 1, clip?(px, py) ?? true else { continue }
                blend(x: px, y: py, color, alpha: alpha)
                drew = true
            }
        }
        // A shape smaller than a pixel still marks its pixel, so far stars and windows never vanish.
        if !drew {
            let (px, py) = (Int((cx * scale).rounded(.down)), Int((cy * scale).rounded(.down)))
            if clip?(px, py) ?? true { blend(x: px, y: py, color, alpha: alpha) }
        }
    }

    /// A closed polygon in logical points, filled even-odd at pixel centers.
    mutating func polygon(_ points: [(x: Double, y: Double)], _ color: SceneRGB, alpha: Double = 1,
                          clip: ((Int, Int) -> Bool)? = nil) {
        guard points.count > 2 else { return }
        let scaled = points.map { ($0.x * scale, $0.y * scale) }
        let minY = max(Int(scaled.map(\.1).min()!.rounded(.down)), 0)
        let maxY = min(Int(scaled.map(\.1).max()!.rounded(.up)), height - 1)
        guard minY <= maxY else { return }
        for py in minY...maxY {
            let sy = Double(py) + 0.5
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
                let start = max(Int((crossings[k] - 0.5).rounded(.up)), 0)
                let end = min(Int((crossings[k + 1] - 0.5).rounded(.down)), width - 1)
                if start <= end {
                    for px in start...end where clip?(px, py) ?? true { blend(x: px, y: py, color, alpha: alpha) }
                }
                k += 2
            }
        }
    }

    /// Premultiplied RGBA, the layout `CGImage` wants.
    var premultipliedPixels: [UInt8] {
        var out = pixels
        for i in stride(from: 0, to: out.count, by: 4) {
            let a = Double(out[i + 3]) / 255
            for c in 0..<3 { out[i + c] = UInt8((Double(out[i + c]) * a).rounded()) }
        }
        return out
    }
}
