import AppKit
import Carbon.HIToolbox

final class AppDelegate: NSObject, NSApplicationDelegate {
    static let colors: [(name: String, color: NSColor)] = [
        ("Red", .systemRed),
        ("Orange", .systemOrange),
        ("Yellow", .systemYellow),
        ("Green", .systemGreen),
        ("Blue", .systemBlue),
        ("Purple", .systemPurple),
        ("White", .white),
        ("Black", .black),
    ]
    static let sizes: [(name: String, width: CGFloat)] = [
        ("Thin", 2),
        ("Medium", 4),
        ("Thick", 8),
        ("Huge", 14),
    ]

    private var overlays: [OverlayWindow] = []
    private var statusItem: NSStatusItem!
    private var hotKey: HotKey!
    private var toggleItem: NSMenuItem!
    private var colorMenu: NSMenu!
    private var sizeMenu: NSMenu!
    private var isDrawing = false
    private var colorIndex = 0
    private var sizeIndex = 1

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildOverlays()
        setUpStatusItem()

        hotKey = HotKey(
            keyCode: kVK_ANSI_D,
            modifiers: UInt32(controlKey | optionKey | cmdKey)
        ) { [weak self] in
            guard let self else { return }
            NSLog("Pen: hotkey fired")
            self.setDrawing(!self.isDrawing)
        }

        // Displays added/removed or resolution changed: rebuild the overlays.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            NSLog("Pen: screen configuration changed")
            self?.buildOverlays()
        }
        NSLog("Pen: launched with %d overlay(s)", overlays.count)
    }

    private func buildOverlays() {
        for overlay in overlays {
            overlay.orderOut(nil)
        }
        overlays = NSScreen.screens.map { screen in
            let overlay = OverlayWindow(screen: screen)
            overlay.drawingView.onEscape = { [weak self] in
                self?.setDrawing(false)
            }
            overlay.drawingView.onColorKey = { [weak self] index in
                self?.selectColor(at: index)
            }
            overlay.drawingView.onSizeKey = { [weak self] delta in
                self?.adjustSize(by: delta)
            }
            overlay.ignoresMouseEvents = !isDrawing
            overlay.orderFrontRegardless()
            return overlay
        }
        applyPenSettings()
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "pencil.tip",
            accessibilityDescription: "Pen"
        )

        let menu = NSMenu()
        toggleItem = NSMenuItem(
            title: "Start Drawing",
            action: #selector(toggleDrawing),
            keyEquivalent: "d"
        )
        toggleItem.keyEquivalentModifierMask = [.control, .option, .command]
        toggleItem.target = self
        menu.addItem(toggleItem)

        let clearItem = NSMenuItem(title: "Clear", action: #selector(clear), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        menu.addItem(.separator())

        colorMenu = NSMenu()
        for (index, entry) in Self.colors.enumerated() {
            let item = NSMenuItem(title: entry.name, action: #selector(selectColorItem(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.image = Self.swatch(for: entry.color)
            colorMenu.addItem(item)
        }
        let colorItem = NSMenuItem(title: "Color", action: nil, keyEquivalent: "")
        colorItem.submenu = colorMenu
        menu.addItem(colorItem)

        sizeMenu = NSMenu()
        for (index, entry) in Self.sizes.enumerated() {
            let item = NSMenuItem(
                title: "\(entry.name) (\(Int(entry.width)) pt)",
                action: #selector(selectSizeItem(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = index
            sizeMenu.addItem(item)
        }
        let sizeItem = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Pen", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
        refreshMenuState()
    }

    private static func swatch(for color: NSColor) -> NSImage {
        let size = NSSize(width: 14, height: 14)
        return NSImage(size: size, flipped: false) { rect in
            let path = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            color.setFill()
            path.fill()
            NSColor.tertiaryLabelColor.setStroke()
            path.lineWidth = 1
            path.stroke()
            return true
        }
    }

    @objc private func toggleDrawing() {
        setDrawing(!isDrawing)
    }

    @objc private func clear() {
        for overlay in overlays {
            overlay.drawingView.clear()
        }
    }

    @objc private func selectColorItem(_ sender: NSMenuItem) {
        selectColor(at: sender.tag)
    }

    @objc private func selectSizeItem(_ sender: NSMenuItem) {
        sizeIndex = sender.tag
        applyPenSettings()
    }

    private func selectColor(at index: Int) {
        guard Self.colors.indices.contains(index) else { return }
        colorIndex = index
        applyPenSettings()
    }

    private func adjustSize(by delta: Int) {
        let newIndex = sizeIndex + delta
        guard Self.sizes.indices.contains(newIndex) else { return }
        sizeIndex = newIndex
        applyPenSettings()
    }

    private func applyPenSettings() {
        for overlay in overlays {
            overlay.drawingView.strokeColor = Self.colors[colorIndex].color
            overlay.drawingView.strokeWidth = Self.sizes[sizeIndex].width
        }
        refreshMenuState()
    }

    private func refreshMenuState() {
        guard let colorMenu, let sizeMenu else { return }
        for item in colorMenu.items {
            item.state = item.tag == colorIndex ? .on : .off
        }
        for item in sizeMenu.items {
            item.state = item.tag == sizeIndex ? .on : .off
        }
    }

    private func setDrawing(_ drawing: Bool) {
        NSLog("Pen: setDrawing(%@)", drawing ? "true" : "false")
        isDrawing = drawing
        toggleItem.title = drawing ? "Stop Drawing" : "Start Drawing"
        for overlay in overlays {
            overlay.ignoresMouseEvents = !drawing
        }
        if drawing {
            NSApp.activate(ignoringOtherApps: true)
            for overlay in overlays {
                overlay.orderFrontRegardless()
                overlay.invalidateCursorRects(for: overlay.drawingView)
            }
            // Keyboard focus starts on the screen the cursor is on; clicking
            // another screen moves it there (see DrawingView.mouseDown).
            let mouse = NSEvent.mouseLocation
            let target = overlays.first { $0.frame.contains(mouse) } ?? overlays.first
            target?.makeKeyAndOrderFront(nil)
        } else {
            // Leaving draw mode wipes the screens — presentation-friendly default.
            for overlay in overlays {
                overlay.drawingView.clear()
                overlay.resignKey()
            }
        }
    }
}
