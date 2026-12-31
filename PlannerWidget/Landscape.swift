import SwiftUI

/// The light in the sky follows the hour, at the same hours as the planner page.
enum Sky: CaseIterable {
    case morning, day, evening, night

    static let hours = [0, 5, 10, 17, 20]

    init(hour: Int) {
        switch hour {
        case 5..<10: self = .morning
        case 10..<17: self = .day
        case 17..<20: self = .evening
        default: self = .night
        }
    }

    var top: Color { [.morning: Color(0x1C2038), .day: Color(0x14293A), .evening: Color(0x201E3A), .night: Color(0x12162C)][self]! }
    var low: Color { [.morning: Color(0x4B4A62), .day: Color(0x33586B), .evening: Color(0x574763), .night: Color(0x363F66)][self]! }
    var glow: Color { [.morning: Color(0xE8B59C), .day: Color(0xA9D9DC), .evening: Color(0xDC9FB4), .night: Color(0xCDD3F2)][self]! }
}

extension Color {
    init(_ hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: opacity)
    }
}

/// The planner's landscape: sky, hills, lake, and the road to a small lit house.
struct Landscape: View {
    var sky: Sky
    /// The far shore.
    var shore: CGFloat
    /// The foot of the house, and its scale.
    var house: CGPoint
    var scale: CGFloat
    var moon: CGPoint
    var moonSize: CGFloat

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height, x = house.x, y = house.y, k = scale
            func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: a, y: b) }
            func fill(_ color: Color, _ draw: (inout Path) -> Void) {
                var path = Path()
                draw(&path)
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            func disc(_ center: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)) }

            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [sky.top, sky.low, Color(0x17323D), Color(0x0B1D25)]), startPoint: .zero, endPoint: p(0, h)))
            if sky == .night {
                for (a, b) in [(0.55, 0.3), (0.68, 0.12), (0.44, 0.1), (0.93, 0.42), (0.3, 0.06)] {
                    context.fill(disc(p(a * w, b * shore), 0.9), with: .color(.white.opacity(0.67)))
                }
            }
            let low = sky == .morning || sky == .evening ? moonSize * 0.7 : 0
            let center = p(moon.x, moon.y + low)
            context.fill(disc(center, moonSize * 4), with: .radialGradient(
                Gradient(colors: [sky.glow.opacity(0.5), sky.glow.opacity(0.16), sky.glow.opacity(0)]), center: center, startRadius: 0, endRadius: moonSize * 4))
            context.fill(disc(center, moonSize), with: .color(sky.glow))

            fill(Color(0xADB4E6, 0.24)) {
                $0.move(to: p(0, shore - 26))
                $0.addCurve(to: p(w * 0.52, shore - 32), control1: p(w * 0.2, shore - 62), control2: p(w * 0.34, shore - 14))
                $0.addCurve(to: p(w, shore - 38), control1: p(w * 0.7, shore - 52), control2: p(w * 0.84, shore - 14))
                $0.addLine(to: p(w, shore)); $0.addLine(to: p(0, shore))
            }
            fill(Color(0x1B2342, 0.72)) {
                $0.move(to: p(0, shore - 8))
                $0.addCurve(to: p(w * 0.58, shore - 16), control1: p(w * 0.2, shore - 30), control2: p(w * 0.36, shore - 2))
                $0.addCurve(to: p(w, shore - 16), control1: p(w * 0.76, shore - 28), control2: p(w * 0.9, shore - 6))
                $0.addLine(to: p(w, shore)); $0.addLine(to: p(0, shore))
            }
            context.fill(Path(CGRect(x: 0, y: shore, width: w, height: max(0, h - shore))), with: .color(Color(0x61BCC3, 0.24)))
            fill(Color(0x071A21, 0.72)) {
                $0.move(to: p(0, y + 22 * k))
                $0.addCurve(to: p(x - 30 * k, y), control1: p(w * 0.25, y + 6 * k), control2: p(x - 80 * k, y + 14 * k))
                $0.addCurve(to: p(w, y - 3 * k), control1: p(x + 6 * k, y - 8 * k), control2: p(x + 50 * k, y + 2 * k))
                $0.addLine(to: p(w, h)); $0.addLine(to: p(0, h))
            }
            var road = Path()
            road.move(to: p(x - 3 * k, y - 2))
            road.addCurve(to: p(x + 2 * k, y + 36 * k), control1: p(x - 22 * k, y + 14 * k), control2: p(x + 28 * k, y + 20 * k))
            road.addCurve(to: p(x + 8 * k, y + 92 * k), control1: p(x - 30 * k, y + 56 * k), control2: p(x + 4 * k, y + 72 * k))
            road.addLine(to: p(x + 38 * k, y + 92 * k))
            road.addCurve(to: p(x + 24 * k, y + 38 * k), control1: p(x + 32 * k, y + 66 * k), control2: p(x + 8 * k, y + 54 * k))
            road.addCurve(to: p(x + 4 * k, y - 2), control1: p(x + 46 * k, y + 18 * k), control2: p(x - 6 * k, y + 12 * k))
            road.closeSubpath()
            let end = min(h, y + 92 * k)
            context.fill(road, with: .linearGradient(Gradient(stops: [
                .init(color: Color(0xADB4E6, 0.54), location: 0), .init(color: Color(0xADB4E6, 0.54), location: 0.5), .init(color: Color(0xADB4E6, 0), location: 1)
            ]), startPoint: p(0, y), endPoint: p(0, end)))
            context.fill(disc(p(x, y - 8 * k), 27 * k), with: .color(Color(0xFFCF9A, 0.12)))

            for (dx, dy, size) in [(-25.0, 3.0, 24.0), (24, 2, 32), (37, 5, 22)] {
                let t = p(x + dx * k, y + dy * k), s = size * k
                let half: [(CGFloat, CGFloat)] = [(0, 1), (0.22, 0.6), (0.12, 0.6), (0.3, 0.28), (0.18, 0.28), (0.36, 0)]
                fill(Color(0x081820)) {
                    $0.addLines(half.map { p(t.x + $0.0 * s, t.y - $0.1 * s) } + half.reversed().map { p(t.x - $0.0 * s, t.y - $0.1 * s) })
                }
            }
            context.fill(Path(CGRect(x: x - 14 * k, y: y - 15 * k, width: 28 * k, height: 15 * k)), with: .color(Color(0x0A1C26)))
            fill(Color(0x46597A)) { $0.addLines([p(x - 18 * k, y - 14 * k), p(x, y - 28 * k), p(x + 18 * k, y - 14 * k)]) }
            for dx in [-10.0, 4.0] {
                context.fill(Path(CGRect(x: x + dx * k, y: y - 10.5 * k, width: 6 * k, height: 6 * k)), with: .color(Color(0xFFCF9A)))
            }
        }
        .accessibilityHidden(true)
    }
}
