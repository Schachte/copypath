import AppKit
import Carbon.HIToolbox

/// Global shortcuts, registered through Carbon so they work without the
/// accessibility permission an event tap would need.
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    var onTrigger: ((HotKeyBinding.Action) -> Void)?

    private var registrations: [UInt32: (action: HotKeyBinding.Action, ref: EventHotKeyRef)] = [:]
    private var nextID: UInt32 = 1
    private var handler: EventHandlerRef?

    private static let signature = OSType(0x43705468) // 'CpTh'

    func apply(_ bindings: [HotKeyBinding]) {
        installHandlerIfNeeded()
        unregisterAll()

        // A combo bound twice would register twice and fire twice; first wins.
        var claimed = Set<String>()
        for binding in bindings where binding.isAssigned {
            let combo = "\(binding.keyCode)-\(binding.modifiers)"
            guard claimed.insert(combo).inserted else { continue }
            register(binding)
        }
    }

    private func register(_ binding: HotKeyBinding) {
        let id = EventHotKeyID(signature: Self.signature, id: nextID)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            binding.keyCode,
            binding.modifiers,
            id,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else { return }
        registrations[nextID] = (binding.action, ref)
        nextID += 1
    }

    private func unregisterAll() {
        for (_, registration) in registrations {
            UnregisterEventHotKey(registration.ref)
        }
        registrations.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &id
                )
                guard status == noErr else { return OSStatus(eventNotHandledErr) }
                let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { center.handle(id: id.id) }
                }
                return noErr
            },
            1,
            &type,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
    }

    private func handle(id: UInt32) {
        guard let registration = registrations[id] else { return }
        onTrigger?(registration.action)
    }
}
