import AppKit

extension HotKeyBinding {
    /// Menus render shortcuts in their own right-hand column, so hand AppKit
    /// the key equivalent rather than gluing symbols onto the title.
    var menuKeyEquivalent: (key: String, modifiers: NSEvent.ModifierFlags) {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & CarbonModifier.command != 0 { flags.insert(.command) }
        if modifiers & CarbonModifier.option != 0 { flags.insert(.option) }
        if modifiers & CarbonModifier.control != 0 { flags.insert(.control) }
        if modifiers & CarbonModifier.shift != 0 { flags.insert(.shift) }
        return (Self.character(for: key), flags)
    }

    private static func character(for key: String) -> String {
        func functionKey(_ scalar: Int) -> String {
            String(UnicodeScalar(UInt32(scalar)) ?? " ")
        }
        switch key {
        case "Space": return " "
        case "↩": return "\r"
        case "⇥": return "\t"
        case "⌫": return functionKey(NSDeleteCharacter)
        case "←": return functionKey(NSLeftArrowFunctionKey)
        case "→": return functionKey(NSRightArrowFunctionKey)
        case "↑": return functionKey(NSUpArrowFunctionKey)
        case "↓": return functionKey(NSDownArrowFunctionKey)
        default:
            if key.hasPrefix("F"), let number = Int(key.dropFirst()), (1...12).contains(number) {
                return functionKey(NSF1FunctionKey + number - 1)
            }
            return key.lowercased()
        }
    }
}
