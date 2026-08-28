import AppKit

/// Full-screen transparent view that captures mouse strokes and renders them
/// as smoothed, variable-width outline polygons (see StrokeGeometry.swift).
final class DrawingView: NSView {
    var strokeColor: NSColor = .systemRed
    var strokeWidth: CGFloat = 4
    var smoothingEnabled = true
    var textFontName: String = "BradleyHandITCTT-Bold"
    var onEscape: (() -> Void)?
    var onColorKey: ((Int) -> Void)?
    var onSizeKey: ((Int) -> Void)?

    private var strokes: [SmoothStroke] = []
    private var currentStroke: SmoothStroke?
    private var textAnnotations: [TextAnnotation] = []
    private var pendingText: PendingText?

    /// Text size tracks pen size, same as strokes.
    private var currentFontSize: CGFloat { max(14, strokeWidth * 7) }
    private var currentFont: NSFont {
        NSFont(name: textFontName, size: currentFontSize) ?? NSFont.systemFont(ofSize: currentFontSize)
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        // Pull keyboard focus (Esc, color/size keys) to the screen being drawn on.
        if window?.isKeyWindow == false {
            window?.makeKey()
        }
        commitPendingText()
        var stroke = SmoothStroke(color: strokeColor, size: strokeWidth, smoothed: smoothingEnabled)
        stroke.add(convert(event.locationInWindow, from: nil))
        currentStroke = stroke
        needsDisplay = true
    }

    override func rightMouseDown(with event: NSEvent) {
        guard event.clickCount == 2 else { return }
        if window?.isKeyWindow == false {
            window?.makeKey()
        }
        commitPendingText()
        let location = convert(event.locationInWindow, from: nil)
        pendingText = PendingText(origin: location, font: currentFont, color: strokeColor)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        currentStroke?.add(convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        currentStroke?.add(convert(event.locationInWindow, from: nil))
        currentStroke?.finish()
        if let stroke = currentStroke {
            strokes.append(stroke)
        }
        currentStroke = nil
        needsDisplay = true
    }

    override func keyDown(with event: NSEvent) {
        if pendingText != nil {
            handleTextEntryKeyDown(event)
            return
        }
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

    /// Double right-click starts text entry (see rightMouseDown). While it's
    /// active, every key types into the buffer instead of triggering the
    /// color/size shortcuts above.
    private func handleTextEntryKeyDown(_ event: NSEvent) {
        switch event.keyCode {
        case 36, 76: // Return / keypad Enter — finish and commit
            commitPendingText()
            return
        case 51, 117: // Delete / Forward Delete — erase what was typed
            deleteLastCharacter()
            return
        case 53: // Esc — cancel just this text entry, stay in draw mode
            pendingText = nil
            needsDisplay = true
            return
        default:
            break
        }
        guard let characters = event.characters else { return }
        for scalar in characters.unicodeScalars where scalar.value >= 0x20 && scalar.value != 0x7f {
            pendingText?.buffer.unicodeScalars.append(scalar)
        }
        needsDisplay = true
    }

    private func deleteLastCharacter() {
        guard let pending = pendingText else { return }
        if pending.buffer.isEmpty {
            pendingText = nil
        } else {
            pendingText?.buffer.removeLast()
        }
        needsDisplay = true
    }

    private func commitPendingText() {
        defer {
            pendingText = nil
            needsDisplay = true
        }
        guard let pending = pendingText, !pending.buffer.isEmpty else { return }
        textAnnotations.append(pending.annotation)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    func clear() {
        strokes = []
        currentStroke = nil
        textAnnotations = []
        pendingText = nil
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        var allStrokes = strokes
        if let currentStroke { allStrokes.append(currentStroke) }
        for stroke in allStrokes {
            ctx.addPath(stroke.path())
            ctx.setFillColor(stroke.color.cgColor)
            ctx.fillPath(using: .winding)
        }

        for annotation in textAnnotations {
            annotation.draw(in: ctx)
        }
        if let pendingText {
            let annotation = pendingText.annotation
            annotation.draw(in: ctx)
            drawCaret(after: annotation, in: ctx)
        }
    }

    private func drawCaret(after annotation: TextAnnotation, in ctx: CGContext) {
        let font = annotation.font
        let x = annotation.origin.x + annotation.width + 2
        ctx.setFillColor(annotation.color.cgColor)
        ctx.fill(CGRect(
            x: x,
            y: annotation.origin.y + font.descender,
            width: max(1.5, font.pointSize * 0.04),
            height: font.ascender - font.descender
        ))
    }
}
