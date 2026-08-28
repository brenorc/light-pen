#!/usr/bin/env swift
// Renders the Light Pen app icon: an Apple-style dark squircle with a
// glowing pencil, matching the pencil.tip glyph already used for the
// menu-bar status item. Run via scripts/build_app.sh (writes a 1024x1024
// PNG to the path given as the first argument).

import AppKit

guard CommandLine.arguments.count > 1 else {
    FileHandle.standardError.write("usage: generate_icon.swift <output.png>\n".data(using: .utf8)!)
    exit(1)
}
let outputPath = CommandLine.arguments[1]
let size: CGFloat = 1024

extension NSImage {
    /// Recolors a template (SF Symbol) image, keeping its alpha shape.
    func tinted(with color: NSColor) -> NSImage {
        let tinted = NSImage(size: self.size)
        tinted.lockFocus()
        color.set()
        NSRect(origin: .zero, size: self.size).fill()
        self.draw(at: .zero, from: .zero, operation: .destinationIn, fraction: 1)
        tinted.unlockFocus()
        return tinted
    }
}

let canvas = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
    guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

    // Apple's macOS squircle: corner radius ~22.37% of the icon size.
    let cornerRadius = rect.width * 0.2237
    let squircle = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
    squircle.addClip()

    // Dark-mode background: near-black graphite gradient, the look shared
    // by system utilities like Terminal/Keychain Access in dark mode.
    let background = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor(calibratedRed: 0.14, green: 0.145, blue: 0.16, alpha: 1).cgColor,
            NSColor(calibratedRed: 0.03, green: 0.03, blue: 0.035, alpha: 1).cgColor,
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        background,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )

    // Soft glass sheen across the top third, standard Apple icon polish.
    ctx.saveGState()
    let sheenRect = CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height / 2)
    ctx.clip(to: sheenRect)
    let sheen = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [NSColor(white: 1, alpha: 0.10).cgColor, NSColor(white: 1, alpha: 0).cgColor] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        sheen,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.midY),
        options: []
    )
    ctx.restoreGState()

    // Warm glow right at the pencil's point — the "light" in Light Pen.
    let glowCenter = CGPoint(x: rect.midX - rect.width * 0.185, y: rect.midY - rect.height * 0.185)
    let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor(calibratedRed: 1.0, green: 0.8, blue: 0.45, alpha: 0.95).cgColor,
            NSColor(calibratedRed: 1.0, green: 0.65, blue: 0.22, alpha: 0).cgColor,
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawRadialGradient(
        glow,
        startCenter: glowCenter, startRadius: 0,
        endCenter: glowCenter, endRadius: rect.width * 0.17,
        options: []
    )

    // Pencil glyph, same SF Symbol family as the menu-bar icon, tinted a
    // warm off-white so it reads clearly against the dark background.
    let config = NSImage.SymbolConfiguration(pointSize: rect.width * 0.5, weight: .medium)
    if let symbol = NSImage(systemSymbolName: "pencil", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let tinted = symbol.tinted(with: NSColor(calibratedRed: 0.98, green: 0.97, blue: 0.94, alpha: 1))
        let symSize = tinted.size
        let symRect = NSRect(
            x: rect.midX - symSize.width / 2,
            y: rect.midY - symSize.height / 2,
            width: symSize.width,
            height: symSize.height
        )
        tinted.draw(in: symRect, from: .zero, operation: .sourceOver, fraction: 1)
    }

    // Hairline edge highlight, matching Apple's icon-grid convention.
    ctx.saveGState()
    let strokePath = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: cornerRadius, yRadius: cornerRadius)
    NSColor(white: 1, alpha: 0.08).setStroke()
    strokePath.lineWidth = 1
    strokePath.stroke()
    ctx.restoreGState()

    return true
}

guard let tiff = canvas.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write("failed to render icon\n".data(using: .utf8)!)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outputPath))
print("Wrote \(outputPath)")
