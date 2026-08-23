import AppKit
import SwiftUI

/// Click, press a combination, done — whatever is held when the key lands is
/// what gets bound, from a single key up to three modifiers plus a key.
/// Escape cancels.
struct ShortcutRecorder: View {
    @Binding var binding: HotKeyBinding

    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button(isRecording ? "Press keys…" : binding.display) {
                isRecording ? stop() : start()
            }
            .frame(width: 130)
            .foregroundStyle(isRecording ? Color.accentColor : .primary)

            Button {
                stop()
                binding = .unassigned(binding.action)
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .disabled(!binding.isAssigned)
            .help("Turn this shortcut off")
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            record(event)
            return nil
        }
    }

    private func stop() {
        isRecording = false
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    private func record(_ event: NSEvent) {
        if event.keyCode == 53 { // Escape
            stop()
            return
        }
        let modifiers = carbonModifiers(from: event.modifierFlags)
        // Four keys is the ceiling, so at most three modifiers ride along.
        guard modifierCount(in: event.modifierFlags) <= 3 else {
            NSSound.beep()
            return
        }
        binding = HotKeyBinding(
            action: binding.action,
            keyCode: UInt32(event.keyCode),
            modifiers: modifiers,
            key: label(for: event)
        )
        stop()
    }

    private func modifierCount(in flags: NSEvent.ModifierFlags) -> Int {
        [.command, .option, .control, .shift].count { flags.contains($0) }
    }

    private func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= CarbonModifier.command }
        if flags.contains(.option) { modifiers |= CarbonModifier.option }
        if flags.contains(.control) { modifiers |= CarbonModifier.control }
        if flags.contains(.shift) { modifiers |= CarbonModifier.shift }
        return modifiers
    }

    private func label(for event: NSEvent) -> String {
        switch event.keyCode {
        case 49: return "Space"
        case 36: return "↩"
        case 48: return "⇥"
        case 51: return "⌫"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        default:
            let characters = event.charactersIgnoringModifiers ?? ""
            return characters.isEmpty ? "Key \(event.keyCode)" : characters.uppercased()
        }
    }
}
