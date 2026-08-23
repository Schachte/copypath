import AppKit
import SwiftUI

/// Hosts the View Path panel: a small floating window opened from the Finder
/// menu, showing every path variant with a copy button each.
@MainActor
final class PathViewerController: NSObject, NSWindowDelegate {
    static let shared = PathViewerController()

    private var panel: NSWindow?
    private var isDismissing = false

    /// The app must not quit out from under the panel when the settings window
    /// closes behind it.
    var isShowing: Bool { panel != nil }

    /// The shortcut is a toggle: pressing it again puts the panel away.
    func toggle(_ request: PathViewerRequest) {
        if isShowing {
            dismiss()
        } else {
            show(request)
        }
    }

    func show(_ request: PathViewerRequest) {
        close()

        // Not an NSPanel: utility panels hide themselves the moment the app
        // deactivates, and the whole point is to paste somewhere else.
        let panel = ViewerWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 320),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "View Path"
        panel.titlebarAppearsTransparent = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        // Follows the user: a shortcut pressed from a full-screen app must not
        // open the window away on some other Space.
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.onCancel = { [weak self] in self?.dismiss() }
        panel.contentViewController = NSHostingController(rootView: PathViewerView(request: request))
        panel.setContentSize(panel.contentViewController?.view.fittingSize ?? panel.frame.size)
        center(panel)

        self.panel = panel
        isDismissing = false
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    /// Closes without side effects — used when one panel replaces another.
    func close() {
        panel?.delegate = nil
        panel?.close()
        panel = nil
    }

    func dismiss() {
        guard let panel, !isDismissing else { return }
        isDismissing = true
        panel.close()
        self.panel = nil
        isDismissing = false
        terminateIfIdle()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !isDismissing else { return true }
        dismiss()
        return false
    }

    func windowWillClose(_ notification: Notification) {
        guard !isDismissing else { return }
        panel = nil
        terminateIfIdle()
    }

    /// Opened straight from Finder, the panel may be the only reason the app is
    /// running at all.
    private func terminateIfIdle() {
        guard !StatusItemController.shared.keepsAppRunningWithoutWindows else {
            StatusItemController.shared.updateActivationPolicy()
            return
        }
        let hasWindows = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        if !hasWindows { NSApp.terminate(nil) }
    }

    private func center(_ panel: NSWindow) {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else {
            panel.center()
            return
        }
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2
        ))
    }
}

/// Escape or space closes it, now that the button is gone.
private final class ViewerWindow: NSWindow {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    override func keyDown(with event: NSEvent) {
        // 49 is space: a quick look at a path deserves a quick look's dismissal.
        guard event.keyCode == 49 else {
            super.keyDown(with: event)
            return
        }
        onCancel?()
    }
}

struct PathViewerView: View {
    let request: PathViewerRequest

    /// Read once, when the panel opens: the same settings the menu would use.
    private let options = SharedSettings.shared.load()

    @State private var copiedKey: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            ForEach(PathTarget.allCases) { target in
                VStack(alignment: .leading, spacing: 4) {
                    Text(target.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(PathForm.allCases) { form in
                        row(target: target, form: form)
                    }
                }
            }
        }
        .padding(16)
        .padding(.bottom, 4)
        .frame(width: 520)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: request.urls[0].path))
                .resizable()
                .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(request.urls.count == 1 ? request.urls[0].lastPathComponent : "\(request.urls.count) items")
                    .font(.headline)
                Text("Relative to \(options.relativeBase.title.lowercased())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func row(target: PathTarget, form: PathForm) -> some View {
        let text = PathFormatter.text(
            for: target,
            form: form,
            urls: request.urls,
            enclosingFolder: request.base,
            options: options
        )
        let key = "\(target.rawValue).\(form.rawValue)"
        let isCopied = copiedKey == key

        return Button {
            PathActions.copy(target, form, from: request)
            copiedKey = key
        } label: {
            HStack(spacing: 8) {
                Text(form.title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .leading)
                Text(text)
                    .font(.system(.callout, design: .monospaced))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .foregroundStyle(isCopied ? Color.green : Color.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(0.5)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Copy \(form.title.lowercased()) path of the \(target.title.lowercased())")
        .task(id: copiedKey) {
            guard isCopied else { return }
            try? await Task.sleep(for: .seconds(1.4))
            if copiedKey == key { copiedKey = nil }
        }
    }
}
