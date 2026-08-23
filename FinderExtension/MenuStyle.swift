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

    /// A rule drawn out of box-drawing characters, wide enough to span the
    /// group's own rows.
    static func rule(spanning titles: [String]) -> NSMenuItem {
        let font = NSFont.menuFont(ofSize: 0)
        let line = String(repeating: "\u{2500}", count: dashCount(spanning: titles, font: font))

        // The plain title is the fallback: if the attributes are dropped, a
        // grey-on-grey line still beats an empty row.
        let item = NSMenuItem(title: line, action: nil, keyEquivalent: "")
        item.isEnabled = false
        item.attributedTitle = NSAttributedString(string: line, attributes: [
            .font: font,
            .foregroundColor: ruleColor,
            .kern: -0.5,
        ])
        return item
    }

    private static func dashCount(spanning titles: [String], font: NSFont) -> Int {
        let dashWidth = max((("\u{2500}" as NSString).size(withAttributes: [.font: font])).width, 1)
        let widest = titles
            .map { ($0 as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        // Rows are indented by their icon, so the rule has that much to cover too.
        let iconAllowance: CGFloat = 22
        return min(64, max(8, Int(((widest + iconAllowance) / dashWidth).rounded(.up))))
    }

    private static var ruleColor: NSColor {
        isDarkAppearance
            ? NSColor.white.withAlphaComponent(0.28)
            : NSColor.black.withAlphaComponent(0.22)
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
