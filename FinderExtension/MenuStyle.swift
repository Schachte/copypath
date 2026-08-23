import AppKit

/// Finder rebuilds the menu we hand it, and two things do not survive the trip:
/// a template image stops following the menu's text colour, and
/// `NSMenuItem.separator()` arrives as blank space rather than a rule. Both are
/// worked around by baking the current appearance into what we send.
enum MenuStyle {
    /// Recomputed per right-click so icons track light/dark switches without a
    /// Finder relaunch.
    static func icons(for actions: [MenuEntry.Action]) -> [String: NSImage] {
        let color: NSColor = isDarkAppearance ? .white : .black
        var images: [String: NSImage] = [:]
        for name in Set(actions.map(\.symbolName)) {
            guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { continue }
            let configured = symbol.withSymbolConfiguration(
                NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
            ) ?? symbol
            images[name] = tinted(configured, with: color)
        }
        return images
    }

    /// A real hairline, drawn into an image, because Finder delivers
    /// `NSMenuItem.separator()` as blank space. Images do survive the trip, and
    /// one as wide as the group's own rows reads as a full-width rule.
    static func rule(spanning titles: [String]) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        item.isEnabled = false
        item.image = ruleImage(width: ruleWidth(spanning: titles))
        return item
    }

    private static func ruleImage(width: CGFloat) -> NSImage {
        let size = NSSize(width: width, height: 1)
        let image = NSImage(size: size)
        image.lockFocus()
        ruleColor.setFill()
        NSRect(origin: .zero, size: size).fill()
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private static func ruleWidth(spanning titles: [String]) -> CGFloat {
        let font = NSFont.menuFont(ofSize: 0)
        let widest = titles
            .map { ($0 as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        // Rows are indented by their icon, and Finder's own items are usually
        // wider still, so err on the generous side.
        return min(460, max(300, widest + 56))
    }

    /// Disabled rows draw their image dimmed, so the line starts stronger than
    /// a separator would.
    private static var ruleColor: NSColor {
        isDarkAppearance
            ? NSColor.white.withAlphaComponent(0.45)
            : NSColor.black.withAlphaComponent(0.40)
    }

    /// Finder's appearance is the system one; the extension has no window of
    /// its own to ask.
    private static var isDarkAppearance: Bool {
        if let style = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") {
            return style.lowercased().contains("dark")
        }
        return NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    private static func tinted(_ image: NSImage, with color: NSColor) -> NSImage {
        let bounds = NSRect(origin: .zero, size: image.size)
        let output = NSImage(size: image.size)
        output.lockFocus()
        image.draw(in: bounds)
        color.set()
        bounds.fill(using: .sourceAtop)
        output.unlockFocus()
        output.isTemplate = false
        return output
    }
}
