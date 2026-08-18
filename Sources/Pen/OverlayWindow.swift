import AppKit

/// Borderless transparent window that floats above everything, including
/// full-screen apps, on every Space. Click-through unless draw mode is on.
final class OverlayWindow: NSWindow {
    let drawingView = DrawingView()

    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        contentView = drawingView
    }

    // Borderless windows refuse key status by default; we need it for Esc.
    override var canBecomeKey: Bool { true }
}
