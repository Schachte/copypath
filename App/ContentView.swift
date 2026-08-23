import SwiftUI

struct ContentView: View {
    @State private var store = SettingsStore()
    @Environment(\.openWindow) private var openWindow

    @State private var contentHeight: CGFloat = 460

    private let statusTimer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()
    private static let width: CGFloat = 500

    var body: some View {
        TabView {
            MenuTab(store: store)
                .tabItem { Label("Menu", systemImage: "filemenu.and.cursorarrow") }
            FormatTab(store: store)
                .tabItem { Label("Format", systemImage: "textformat") }
            ShortcutsTab(store: store)
                .tabItem { Label("Shortcuts", systemImage: "command") }
            GeneralTab(store: store)
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: Self.width, height: contentHeight)
        .background(heightProbe)
        .onReceive(statusTimer) { _ in store.refreshExtensionStatus() }
        .onAppear {
            StatusItemController.shared.openSettings = { openWindow(id: "main") }
            StatusItemController.shared.apply(isVisible: store.options.showsStatusItem)
        }
        .onChange(of: store.options.showsStatusItem) { _, isVisible in
            StatusItemController.shared.apply(isVisible: isVisible)
        }
    }

    /// Every tab laid out off screen at once, so the window can be as tall as
    /// the tallest one and never taller — no scrolling, no dead space, and no
    /// resize when switching tabs.
    private var heightProbe: some View {
        ZStack {
            MenuTab(store: store)
            FormatTab(store: store)
            ShortcutsTab(store: store)
            GeneralTab(store: store)
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .hidden()
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: TallestTabKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(TallestTabKey.self) { measured in
            guard measured > 0 else { return }
            // Room for the tab bar itself.
            contentHeight = measured + 38
        }
    }
}

private struct TallestTabKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Menu

private struct MenuTab: View {
    @Bindable var store: SettingsStore

    var body: some View {
        Form {
            Section {
                MenuEditorView(entries: $store.entries, showsSeparators: $store.options.showsMenuSeparators)
                    .padding(.vertical, 4)
            } header: {
                Text("What Finder shows when you right-click")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Format

private struct FormatTab: View {
    @Bindable var store: SettingsStore

    var body: some View {
        Form {
            Section("Relative path") {
                Picker("Measured from", selection: $store.options.relativeBase) {
                    ForEach(RelativeBase.allCases) { base in
                        Text(base.title).tag(base)
                    }
                }
                Caption(store.options.relativeBase.detail)
            }

            Section("Formatting") {
                Toggle("Shorten home folder to ~", isOn: $store.options.abbreviateHome)
                Toggle("Quote paths a shell would misread", isOn: $store.options.quoteWhenNeeded)
                Picker("Multiple items", selection: $store.options.separator) {
                    ForEach(PathSeparator.allCases) { separator in
                        Text(separator.title).tag(separator)
                    }
                }
            }

            Section("Preview") {
                PreviewRow(title: "Absolute", text: PathPreview.absolute(options: store.options))
                PreviewRow(title: "Relative", text: PathPreview.relative(options: store.options))
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Shortcuts

private struct ShortcutsTab: View {
    @Bindable var store: SettingsStore

    var body: some View {
        Form {
            Section("Global shortcuts") {
                ForEach($store.hotKeys) { $binding in
                    LabeledContent(binding.action.title) {
                        ShortcutRecorder(binding: $binding)
                    }
                }
                Caption("Click a shortcut and press any combination of one to four keys — a bare function key, or up to three modifiers and a key. They act on the current Finder selection, or on the folder the front window is showing, and macOS asks once for permission to control Finder.")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - General

private struct GeneralTab: View {
    @Bindable var store: SettingsStore

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        Form {
            Section("Finder extension") {
                LabeledContent("Status") {
                    Label(
                        store.isExtensionEnabled ? "Enabled" : "Not enabled",
                        systemImage: store.isExtensionEnabled ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(store.isExtensionEnabled ? Color.green : Color.orange)
                }
                if !store.isExtensionEnabled {
                    Caption("Turn on Copy Path under System Settings → General → Login Items & Extensions → Finder extensions.")
                }
                Button("Open Finder Extension Settings…") { store.openExtensionSettings() }
            }

            Section("Menu bar") {
                Toggle("Show icon in the menu bar", isOn: $store.options.showsStatusItem)
                Caption("Keeps Copy Path running after you close this window, with settings and quit in the menu bar.")
            }

            Section("Feedback") {
                Toggle("Show a toast when copying", isOn: $store.options.showsToast)
                Caption("A banner drops under the menu bar with what was copied. Shortcuts and toasts both need Copy Path running, so keep the menu bar icon on.")
            }

            Section {
                LabeledContent("Copy Path", value: version)
                Caption("Right-click anything in Finder to copy its path.")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Pieces

private struct Caption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct PreviewRow: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(text)
                .font(.system(.callout, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A fixed sample rendered through the real formatter, so the preview cannot
/// drift from what the extension copies.
private enum PathPreview {
    private static let home = "/Users/you"
    private static let repositoryRoot = "\(home)/Developer/acme web"
    private static let file = URL(fileURLWithPath: "\(repositoryRoot)/src/app/main.swift")
    private static let folder = URL(fileURLWithPath: "\(repositoryRoot)/src/app", isDirectory: true)
    private static let probe = DirectoryProbe { $0 == repositoryRoot }

    static func absolute(options: PathOptions) -> String {
        PathFormatter.absoluteText(for: [file], options: options, home: home)
    }

    static func relative(options: PathOptions) -> String {
        PathFormatter.relativeText(
            for: [file],
            enclosingFolder: folder,
            options: options,
            home: home,
            probe: probe
        )
    }
}
