import AppKit

struct Stroke {
    var points: [CGPoint]
    var color: NSColor
    var width: CGFloat
}

/// Full-screen transparent view that captures mouse strokes and renders them
/// as raw polylines. Smoothing replaces the polyline rendering in Phase 2.
final class DrawingView: NSView {
    var strokeColor: NSColor = .systemRed
    var strokeWidth: CGFloat = 4
    var onEscape: (() -> Void)?
    var onColorKey: ((Int) -> Void)?
    var onSizeKey: ((Int) -> Void)?

    private var strokes: [Stroke] = []
    private var currentStroke: Stroke?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        NSLog("Pen: mouseDown at %@", NSStringFromPoint(event.locationInWindow))
        // Pull keyboard focus (Esc, color/size keys) to the screen being drawn on.
        if window?.isKeyWindow == false {
            window?.makeKey()
        }
        currentStroke = Stroke(
            points: [convert(event.locationInWindow, from: nil)],
            color: strokeColor,
            width: strokeWidth
        )
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        currentStroke?.points.append(convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        currentStroke?.points.append(convert(event.locationInWindow, from: nil))
        if let stroke = currentStroke, stroke.points.count > 1 {
            strokes.append(stroke)
        }
        NSLog("Pen: mouseUp — %d stroke(s), last has %d point(s)", strokes.count, strokes.last?.points.count ?? 0)
        currentStroke = nil
        needsDisplay = true
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: // Esc
            onEscape?()
            return
        case 51, 117: // Delete / Forward Delete
            clear()
            return
        default:
            break
        }

        guard let character = event.charactersIgnoringModifiers?.first else {
            super.keyDown(with: event)
            return
        }
        switch character {
        case "1"..."8":
            onColorKey?(character.wholeNumberValue! - 1)
        case "[":
            onSizeKey?(-1)
        case "]":
            onSizeKey?(1)
        default:
            super.keyDown(with: event)
        }
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    func clear() {
        strokes = []
        currentStroke = nil
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        var allStrokes = strokes
        if let currentStroke { allStrokes.append(currentStroke) }
        for stroke in allStrokes where stroke.points.count > 1 {
            ctx.setStrokeColor(stroke.color.cgColor)
            ctx.setLineWidth(stroke.width)
            ctx.beginPath()
            ctx.move(to: stroke.points[0])
            for point in stroke.points.dropFirst() {
                ctx.addLine(to: point)
            }
            ctx.strokePath()
        }
    }
}
