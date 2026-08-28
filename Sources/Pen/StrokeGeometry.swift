import AppKit

/// One smoothed stroke, modeled on the perfect-freehand algorithm
/// (MIT, Steve Ruiz — https://github.com/steveruizok/perfect-freehand).
///
/// Matches Canva's presenter pen per our video analysis:
/// - streamline filtering while drawing (line trails the pointer slightly)
/// - no post-release refit — the stroke freezes exactly as drawn
/// - velocity-simulated pressure: slow segments render slightly thicker
/// - round caps, preserved sharp corners, filled outline polygon
struct SmoothStroke {
    struct Sample {
        var point: CGPoint
        var pressure: CGFloat
        var vector: CGVector // unit direction from the previous sample
        var runningLength: CGFloat
    }

    var color: NSColor
    var size: CGFloat // nominal diameter at neutral pressure
    var smoothed: Bool

    /// 0 = raw pointer, 1 = maximum trailing. Canva's lag reads as ~0.5.
    var streamline: CGFloat = 0.5
    /// How strongly speed modulates width. Video shows mild variation.
    var thinning: CGFloat = 0.45

    private(set) var rawPoints: [CGPoint] = []
    private(set) var samples: [Sample] = []
    private var cachedPath: CGPath?

    private static let pressureChangeRate: CGFloat = 0.275
    private static let capSteps = 13

    init(color: NSColor, size: CGFloat, smoothed: Bool) {
        self.color = color
        self.size = size
        self.smoothed = smoothed
    }

    mutating func add(_ raw: CGPoint) {
        rawPoints.append(raw)
        let t = 0.15 + (1 - streamline) * 0.85
        append(raw, interpolation: t)
    }

    /// Freeze the stroke: land the tail on the actual pointer-up position and
    /// cache the outline so finished strokes cost nothing to redraw.
    mutating func finish() {
        if let raw = rawPoints.last {
            append(raw, interpolation: 1)
        }
        cachedPath = smoothed ? outlinePath() : polylinePath()
    }

    private mutating func append(_ raw: CGPoint, interpolation t: CGFloat) {
        guard let prev = samples.last else {
            samples.append(Sample(point: raw, pressure: 0.3, vector: .zero, runningLength: 0))
            return
        }
        let point = CGPoint(
            x: prev.point.x + (raw.x - prev.point.x) * t,
            y: prev.point.y + (raw.y - prev.point.y) * t
        )
        let distance = hypot(point.x - prev.point.x, point.y - prev.point.y)
        guard distance > 0.1 else { return }
        let vector = CGVector(dx: (point.x - prev.point.x) / distance, dy: (point.y - prev.point.y) / distance)
        // Simulated pressure: eased toward "high when slow, low when fast".
        let sp = min(1, distance / size)
        let target = min(1, 1 - sp)
        let pressure = min(1, prev.pressure + (target - prev.pressure) * (sp * Self.pressureChangeRate))
        samples.append(Sample(point: point, pressure: pressure, vector: vector, runningLength: prev.runningLength + distance))
    }

    private func radius(for pressure: CGFloat) -> CGFloat {
        max(0.5, size * (0.5 - thinning * (0.5 - pressure)))
    }

    func path() -> CGPath {
        if let cachedPath { return cachedPath }
        return smoothed ? outlinePath() : polylinePath()
    }

    /// Raw polyline fallback (debug A/B toggle), rendered as a stroked path.
    private func polylinePath() -> CGPath {
        let path = CGMutablePath()
        guard rawPoints.count > 1 else {
            if let p = rawPoints.first {
                path.addEllipse(in: CGRect(x: p.x - size / 2, y: p.y - size / 2, width: size, height: size))
            }
            return path
        }
        path.addLines(between: rawPoints)
        return path.copy(
            strokingWithWidth: size, lineCap: .round, lineJoin: .round, miterLimit: 10
        )
    }

    /// Variable-width outline polygon: left/right edges offset perpendicular
    /// to travel by the pressure radius, half-circle fans at sharp reversals,
    /// round caps at both ends.
    private func outlinePath() -> CGPath {
        let path = CGMutablePath()
        guard samples.count > 1, samples.last!.runningLength > 1 else {
            let p = samples[0].point
            let r = radius(for: 0.5)
            path.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
            return path
        }

        var leftPts: [CGPoint] = []
        var rightPts: [CGPoint] = []
        var prevVector = samples[1].vector
        // Decimating outline points below this spacing removes edge raggedness
        // from sample-to-sample direction noise without touching corners.
        let minDistance = size * 0.4
        var lastLeft: CGPoint?
        var lastRight: CGPoint?

        for (index, sample) in samples.enumerated().dropFirst() {
            let r = radius(for: sample.pressure)
            let point = sample.point

            // Direction reversed: wrap both edges around the turn point so the
            // corner stays crisp with no self-intersection artifacts.
            if prevVector.dx * sample.vector.dx + prevVector.dy * sample.vector.dy < 0 {
                let perp = CGVector(dx: -prevVector.dy * r, dy: prevVector.dx * r)
                let left = CGPoint(x: point.x + perp.dx, y: point.y + perp.dy)
                let right = CGPoint(x: point.x - perp.dx, y: point.y - perp.dy)
                for step in 0...Self.capSteps {
                    let angle = CGFloat.pi * CGFloat(step) / CGFloat(Self.capSteps)
                    leftPts.append(Self.rotate(left, around: point, by: -angle))
                    rightPts.append(Self.rotate(right, around: point, by: angle))
                }
                lastLeft = leftPts.last
                lastRight = rightPts.last
                prevVector = sample.vector
                continue
            }

            // Averaging with the next sample's direction smooths the edge.
            var direction = sample.vector
            if index + 1 < samples.count {
                let next = samples[index + 1].vector
                let sum = CGVector(dx: direction.dx + next.dx, dy: direction.dy + next.dy)
                let len = hypot(sum.dx, sum.dy)
                if len > 0.001 {
                    direction = CGVector(dx: sum.dx / len, dy: sum.dy / len)
                }
            }
            let perp = CGVector(dx: -direction.dy * r, dy: direction.dx * r)
            let left = CGPoint(x: point.x + perp.dx, y: point.y + perp.dy)
            let right = CGPoint(x: point.x - perp.dx, y: point.y - perp.dy)
            let isLast = index == samples.count - 1
            if isLast || lastLeft == nil || hypot(left.x - lastLeft!.x, left.y - lastLeft!.y) > minDistance {
                leftPts.append(left)
                lastLeft = left
            }
            if isLast || lastRight == nil || hypot(right.x - lastRight!.x, right.y - lastRight!.y) > minDistance {
                rightPts.append(right)
                lastRight = right
            }
            prevVector = sample.vector
        }

        guard let leftEnd = leftPts.last, let rightStart = rightPts.first else { return path }
        var polygon = leftPts
        let last = samples.last!.point
        let first = samples[0].point
        // End cap: left edge around the tip to the right edge.
        for step in 1..<Self.capSteps {
            let angle = -CGFloat.pi * CGFloat(step) / CGFloat(Self.capSteps)
            polygon.append(Self.rotate(leftEnd, around: last, by: angle))
        }
        polygon.append(contentsOf: rightPts.reversed())
        // Start cap: right edge around the back of the start to the left edge.
        for step in 1..<Self.capSteps {
            let angle = -CGFloat.pi * CGFloat(step) / CGFloat(Self.capSteps)
            polygon.append(Self.rotate(rightStart, around: first, by: angle))
        }

        path.addLines(between: polygon)
        path.closeSubpath()
        return path
    }

    private static func rotate(_ p: CGPoint, around center: CGPoint, by angle: CGFloat) -> CGPoint {
        let s = sin(angle), c = cos(angle)
        let dx = p.x - center.x, dy = p.y - center.y
        return CGPoint(x: center.x + dx * c - dy * s, y: center.y + dx * s + dy * c)
    }
}
