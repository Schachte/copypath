import AppKit
import SwiftUI

/// The "Copied" flash: a borderless, click-through panel under the menu bar,
/// where macOS puts its own transient banners. It never takes focus from
/// whatever the user is actually doing.
@MainActor
final class ToastCenter {
    static let shared = ToastCenter()

    /// Posted by the extension after it copies, since the extension has no way
    /// to put anything on screen itself.
    static let didCopyNotification = Notification.Name("com.schachte.CopyPath.didCopy")

    private var panel: NSPanel?
    private var dismissal: Task<Void, Never>?

    func observeExtensionCopies() {
        DistributedNotificationCenter.default().addObserver(
            forName: Self.didCopyNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            MainActor.assumeIsolated {
                guard SharedSettings.shared.load().showsToast else { return }
                self?.show(message: "Copied", detail: notification.object as? String)
            }
        }
    }

    func show(
        message: String,
        detail: String? = nil,
        symbol: String = "checkmark.circle.fill",
        tint: Color = .green
    ) {
        dismissal?.cancel()
        panel?.close()

        // Size from SwiftUI's own ideal size. Laying the view out inside a
        // stub window first collapses the text to nothing and never recovers.
        let hosting = NSHostingView(rootView: ToastView(message: message, detail: detail, symbol: symbol, tint: tint))
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.intrinsicContentSize

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let resting = restingFrame(size: size)
        panel.setFrame(resting.offsetBy(dx: 0, dy: Self.slide), display: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        // Drops in from the menu bar, the way macOS's own banners arrive.
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(resting, display: true)
        }

        self.panel = panel
        dismissal = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            self?.dismiss(panel)
        }
    }

    private func dismiss(_ panel: NSPanel) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
            panel.animator().setFrame(panel.frame.offsetBy(dx: 0, dy: Self.slide), display: true)
        } completionHandler: { [weak self] in
            panel.close()
            if self?.panel === panel { self?.panel = nil }
        }
    }

    private static let slide: CGFloat = 12

    /// Centred under the menu bar of whichever screen the pointer is on.
    private func restingFrame(size: NSSize) -> NSRect {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: size.width, height: size.height)
        return NSRect(
            x: visible.midX - size.width / 2,
            y: visible.maxY - size.height - 10,
            width: size.width,
            height: size.height
        )
    }
}

private struct ToastView: View {
    let message: String
    let detail: String?
    let symbol: String
    let tint: Color

    /// Square-ish by request: 3pt is the most rounding this thing gets.
    private let corner: CGFloat = 3

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, tint)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(message)
                    .font(.headline)
                    .foregroundStyle(.white)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: 560)
        .background(
            // Fully opaque: this has to read at a glance over whatever happens
            // to be on screen, which is usually a wall of text.
            RoundedRectangle(cornerRadius: corner)
                .fill(Color(red: 0.11, green: 0.11, blue: 0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: corner)
                .strokeBorder(.white.opacity(0.16))
        )
        .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
        .padding(10)
    }
}
