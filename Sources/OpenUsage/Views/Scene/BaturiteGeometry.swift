import Foundation

/// Where everything in Baturité stands, in the scene's logical points: 372 wide, the serra across the top, the
/// town from y 172 down to the panel's bottom. Built once from fixed seeds, so the town looks the same on every
/// launch.
enum BaturiteGeometry {
    static let width: Double = 372
    /// How far the whole scene sits below the panel's top, so the segments and the clock stand on open sky.
    static let skyLift: Double = 48
    static let serraBase: Double = 178
    static let townTop: Double = 172

    /// The serra's skyline, with the Pico Alto side higher on the right.
    static func ridge(_ x: Double) -> Double {
        100 - 24 * exp(-pow((x - 255) / 115, 2)) - 16 * exp(-pow((x - 80) / 70, 2)) - (SceneNoise.value(x / 14, 3) - 0.5) * 6
    }

    /// The hazier range behind it.
    static func farRidge(_ x: Double) -> Double {
        86 - 10 * sin(x / 60 + 1) - (SceneNoise.value(x / 20, 9) - 0.5) * 5
    }

    /// Below this line the slope dries to brown in the dry season; the forest above stays green.
    static func dryLine(_ x: Double) -> Double {
        146 + sin(x / 40) * 6
    }

    /// How deep a point sits in one of the gullies that run down the serra, 0 on a spur to 1 in a gully's bed.
    static func gullyDepth(x: Double, y: Double) -> Double {
        let below = max(0, y - ridge(x))
        var depth = 0.0
        for (index, start) in [58.0, 142.0, 214.0, 292.0, 350.0].enumerated() {
            let bed = start + sin(y / 11 + Double(index)) * 5 + below * (index % 2 == 0 ? 0.3 : -0.25)
            depth = max(depth, 1 - min(abs(x - bed) / 9, 1))
        }
        return depth * min(below / 12, 1)
    }

    /// Granite outcrops showing through the forest.
    static let outcrops: [(x: Double, y: Double, size: Double)] = [(96, 104, 4), (186, 112, 3.5), (268, 96, 5), (312, 132, 3.5), (20, 128, 3)]

    struct Crown { let x, y, size, tone, highlight: Double }
    struct House { let x, y, width: Double; let wall: Int; let lit: Double }
    struct Roof {
        let x, y, width, height: Double
        let tone: Int
        let lit: Double
        let isStreet: Bool
        let row: Int

        var wallHeight: Double { 3 + Double(row) * 0.8 }
        var footY: Double { y + height + wallHeight }
    }

    /// Tree crowns covering the serra, back to front.
    static let crowns: [Crown] = {
        var random = SceneRandom(seed: 12)
        return (0..<900).map { _ in
            let x = random.next() * 380 - 4
            let top = ridge(x) + 3
            let y = top + random.next() * (serraBase - top)
            return Crown(x: x, y: y, size: 3.2 + random.next() * 4.2, tone: random.next(), highlight: random.next())
        }.sorted { $0.y < $1.y }
    }()

    /// The houses climbing the foot of the serra.
    static let slopeHouses: [House] = {
        var random = SceneRandom(seed: 21)
        return (0..<30).map { _ in
            House(x: 8 + random.next() * 356, y: 158 + random.next() * 18, width: 6 + random.next() * 4,
                  wall: Int(random.next() * 4), lit: random.next())
        }
    }()

    /// The town's terracotta roofs, row by row, larger as they come closer.
    static let roofs: [Roof] = {
        var random = SceneRandom(seed: 33)
        var roofs: [Roof] = []
        // Enough rows to reach the bottom of the tallest panel; the near rows sit under the cards.
        for row in 0..<26 {
            let rowY = 176 + Double(row * row) * 0.9 + Double(row) * 8
            let rowHeight = 5 + Double(row) * 0.9
            var x = -8 + random.next() * 6
            while x < 380 {
                let width = 9 + random.next() * 12 + Double(row)
                roofs.append(Roof(x: x, y: rowY, width: width, height: rowHeight, tone: Int(random.next() * 3),
                                  lit: random.next(), isStreet: random.next() < 0.12, row: row))
                x += width + (random.next() < 0.2 ? 6 + Double(row) : 1.5)
            }
        }
        return roofs.filter { !Avenue.covers($0) }
    }()

    /// The imperial palms around the Mosteiro: trunk x, crown y, trunk height.
    static let palms: [(x: Double, crown: Double, height: Double)] = [(34, 112, 30), (52, 108, 34), (122, 114, 28), (100, 110, 32), (112, 115, 26)]

    /// The Matriz's frame: towers on both sides, a scrolled pediment between them.
    enum Matriz {
        static let left: Double = Avenue.axisX - 45, right: Double = Avenue.axisX + 45, bodyTop: Double = 150, base: Double = 246
        static let tower: Double = 22, towerTop: Double = 118, domeTip: Double = 96
    }

    static let chapelX: Double = 250

    enum Avenue {
        static let axisX: Double = 186
        static let apexY: Double = Matriz.base
        static let apexHalfWidth: Double = 7
        static let halfWidthGrowth: Double = 0.6
        static let sidewalkWidth: Double = 2.5
        static let carLaneShare: Double = 0.45

        static func halfWidth(at y: Double) -> Double { y < apexY ? 0 : apexHalfWidth + (y - apexY) * halfWidthGrowth }

        static func carLane(at y: Double) -> Double { axisX + halfWidth(at: y) * carLaneShare }

        static func covers(_ roof: Roof) -> Bool {
            let reach = halfWidth(at: roof.footY)
            guard reach > 0 else { return false }
            let straddlesAxis = roof.x <= axisX && axisX <= roof.x + roof.width
            let distanceToAxis = straddlesAxis ? 0 : min(abs(roof.x - axisX), abs(roof.x + roof.width - axisX))
            return distanceToAxis < reach + sidewalkWidth
        }
    }

    enum Plaza {
        static let left: Double = Avenue.axisX - 105, right: Double = Avenue.axisX + 105
        static let top: Double = Matriz.base, bottom: Double = 286
    }

    enum Mosteiro {
        static let x: Double = 32, y: Double = 120, width: Double = 92, height: Double = 26
    }

    /// Where the wildfire starts, on the dry slope below the Mosteiro, and how far it has burnt for a fire.
    enum Burn {
        static let centerX: Double = 118, centerY: Double = 176
        /// The burnt area's horizontal radius; its vertical radius is 0.42 of it.
        static func radius(for fire: SceneFire) -> Double {
            switch fire {
            case .calm: 0
            // Out leaves a little more than the largest blaze burnt: ground does not grow back when a limit runs out.
            case .out: 170
            case .flame(let intensity), .blaze(let intensity): 30 + intensity * 130
            }
        }

        /// The edge is irregular: the radius swells and shrinks with the angle, as a real burn does.
        static func edge(angle: Double, radius: Double) -> Double {
            radius * (0.72 + 0.55 * SceneNoise.value(angle * 2.2 + 4, 1.7))
        }

        static func contains(x: Double, y: Double, radius: Double) -> Bool {
            guard radius > 0 else { return false }
            var angle = atan2((y - centerY) / 0.42, x - centerX)
            if angle < 0 { angle += 2 * .pi }
            let r = edge(angle: angle, radius: radius)
            let (dx, dy) = ((x - centerX) / r, (y - centerY) / (r * 0.42))
            return dx * dx + dy * dy < 1
        }
    }
}
