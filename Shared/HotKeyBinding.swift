import Foundation

/// Carbon modifier masks, spelled out so this file stays free of Carbon itself
/// and can compile into the extension alongside the app.
enum CarbonModifier {
    static let command: UInt32 = 256
    static let shift: UInt32 = 512
    static let option: UInt32 = 2048
    static let control: UInt32 = 4096
}

/// A global shortcut for one of the things the Finder menu can do.
struct HotKeyBinding: Codable, Equatable, Identifiable {
    enum Action: String, Codable, CaseIterable, Identifiable {
        case viewPath
        case copyAbsolute
        case copyRelative

        var id: String { rawValue }

        var title: String {
            switch self {
            case .viewPath: return "View Path"
            case .copyAbsolute: return "Copy Absolute Path"
            case .copyRelative: return "Copy Relative Path"
            }
        }
    }

    /// Nothing registers for this; the shortcut is off.
    static let unassignedKeyCode: UInt32 = 0xFFFF

    var action: Action
    var keyCode: UInt32
    var modifiers: UInt32
    /// What the recorded key prints as — "P", "↩", "Space".
    var key: String

    var id: String { action.rawValue }
    var isAssigned: Bool { keyCode != Self.unassignedKeyCode }

    var display: String {
        guard isAssigned else { return "None" }
        var text = ""
        if modifiers & CarbonModifier.control != 0 { text += "⌃" }
        if modifiers & CarbonModifier.option != 0 { text += "⌥" }
        if modifiers & CarbonModifier.shift != 0 { text += "⇧" }
        if modifiers & CarbonModifier.command != 0 { text += "⌘" }
        return text + key
    }

    static func unassigned(_ action: Action) -> HotKeyBinding {
        HotKeyBinding(action: action, keyCode: unassignedKeyCode, modifiers: 0, key: "")
    }

    /// ⌃⌥⌘ keeps clear of Finder's own ⌥⌘C.
    static let defaults: [HotKeyBinding] = {
        let modifiers = CarbonModifier.control | CarbonModifier.option | CarbonModifier.command
        return [
            HotKeyBinding(action: .viewPath, keyCode: 35, modifiers: modifiers, key: "P"),
            HotKeyBinding(action: .copyAbsolute, keyCode: 8, modifiers: modifiers, key: "C"),
            HotKeyBinding(action: .copyRelative, keyCode: 15, modifiers: modifiers, key: "R"),
        ]
    }()
}
