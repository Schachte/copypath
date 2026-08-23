import AppKit
import SwiftUI

/// Hosts the View Path panel: a small floating window opened from the Finder
/// menu, showing every path variant with a copy button each.
@MainActor
final class PathViewerController: NSObject, NSWindowDelegate {
    static let shared = PathViewerController()

    private var panel: NSPanel?

    /// The app must not quit out from under the panel when the settings window
    /// closes behind it.
    var isShowing: Bool { panel != nil }

    func show(_ request: PathViewerRequest) {
        close()

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 320),
            styleMask: [.titled, .closable, .utilityWindow, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "View Path"
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentViewController = NSHostingController(
            rootView: PathViewerView(request: request, close: { [weak self] in self?.dismiss() })
        )
        panel.setContentSize(panel.contentViewController?.view.fittingSize ?? panel.frame.size)
        position(panel)

        self.panel = panel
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
        close()
        terminateIfIdle()
    }

    func windowWillClose(_ notification: Notification) {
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

    /// Anchored to the pointer, since it opens straight out of a right-click,
    /// then nudged back on screen.
    private func position(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else {
            panel.center()
            return
        }
        let size = panel.frame.size
        let visible = screen.visibleFrame
        let x = min(max(mouse.x - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        let y = min(max(mouse.y - size.height - 8, visible.minY + 8), visible.maxY - size.height - 8)
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

struct PathViewerView: View {
    let request: PathViewerRequest
    let close: () -> Void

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
            HStack {
                Spacer()
                Button("Close", action: close)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(16)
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
