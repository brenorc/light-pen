import AppKit
import CoreText

/// A committed piece of hand-written text. Rendered with Core Text directly
/// against the CGContext so it draws correctly in DrawingView's unflipped
/// coordinate space, matching how strokes are rendered in
/// StrokeGeometry.swift (no NSAttributedString.draw(at:), which assumes a
/// flipped view).
struct TextAnnotation {
    var text: String
    var origin: CGPoint // baseline, left edge — where the double right-click landed
    var font: NSFont
    var color: NSColor

    private var line: CTLine { CTLineCreateWithAttributedString(Self.attributedString(text, font: font, color: color)) }

    func draw(in ctx: CGContext) {
        guard !text.isEmpty else { return }
        ctx.saveGState()
        ctx.textPosition = origin
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    /// Width of the rendered text, used to place the caret while editing.
    var width: CGFloat {
        guard !text.isEmpty else { return 0 }
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    private static func attributedString(_ text: String, font: NSFont, color: NSColor) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    }
}

/// In-progress text entry, started by a double right-click. Accumulates
/// keystrokes until Enter commits it as a TextAnnotation or Delete discards
/// it (see DrawingView.handleTextEntryKeyDown). Style is frozen at the
/// moment entry begins, the same way SmoothStroke freezes color/size at
/// mouseDown.
struct PendingText {
    var origin: CGPoint
    var buffer: String = ""
    var font: NSFont
    var color: NSColor

    var annotation: TextAnnotation {
        TextAnnotation(text: buffer, origin: origin, font: font, color: color)
    }
}
