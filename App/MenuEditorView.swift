import SwiftUI

/// A stand-in for Finder's context menu that is also the editor for it:
/// right-click a row to rename, move, or remove it.
struct MenuEditorView: View {
    @Binding var entries: [MenuEntry]
    @Binding var showsSeparators: Bool
    /// Shown in the rows the way Finder shows them, so the preview matches.
    var hotKeys: [HotKeyBinding] = []

    @State private var hoveredID: UUID?
    @State private var renaming: MenuEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            menuPreview
            showInMenu
            HStack(spacing: 12) {
                Toggle("Separators", isOn: $showsSeparators)
                    .toggleStyle(.checkbox)
                Button("Restore Defaults") { entries = MenuEntry.defaults }
                    .disabled(isDefault)
                Spacer(minLength: 0)
                Text("Right-click a row to edit")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(item: $renaming) { entry in
            RenameSheet(title: entry.title) { newTitle in
                guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
                entries[index].title = newTitle
            }
        }
    }

    /// Which rows Finder shows. Turning one on appends it to the menu; the
    /// preview above is where it gets renamed or reordered.
    private var showInMenu: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
            GridRow {
                Text("Show in menu")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(PathForm.allCases) { form in
                    Text(form.title).font(.caption).foregroundStyle(.secondary)
                }
            }
            ForEach(PathTarget.allCases) { target in
                GridRow {
                    Text(target.title)
                    ForEach(PathForm.allCases) { form in
                        Toggle("", isOn: binding(for: .copying(target, form)))
                            .labelsHidden()
                    }
                }
            }
            GridRow {
                Toggle("View Path panel", isOn: binding(for: .viewPath))
                    .toggleStyle(.checkbox)
                    .gridCellColumns(3)
            }
        }
    }

    private var isDefault: Bool {
        entries.map(\.action) == MenuEntry.defaults.map(\.action)
            && entries.allSatisfy { $0.title == $0.action.defaultTitle }
    }

    private func binding(for action: MenuEntry.Action) -> Binding<Bool> {
        Binding(
            get: { entries.contains { $0.action == action } },
            set: { isOn in
                if isOn {
                    guard !entries.contains(where: { $0.action == action }) else { return }
                    entries.append(MenuEntry(action: action))
                } else {
                    entries.removeAll { $0.action == action }
                }
            }
        )
    }

    private var menuPreview: some View {
        VStack(alignment: .leading, spacing: 0) {
            ghostRow("Quick Actions", showsSubmenuChevron: true)
            if entries.isEmpty {
                Text("No items — Finder shows nothing from Copy Path.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            } else {
                if showsSeparators { menuDivider }
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    row(for: entry, at: index)
                }
                if showsSeparators { menuDivider }
            }
            ghostRow("Tags…", showsSubmenuChevron: false)
        }
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
    }

    private func row(for entry: MenuEntry, at index: Int) -> some View {
        let isHovered = hoveredID == entry.id
        return HStack(spacing: 8) {
            Image(systemName: entry.action.symbolName)
                .frame(width: 16)
            Text(entry.title)
            Spacer(minLength: 12)
            if let shortcut = shortcut(for: entry.action) {
                Text(shortcut)
                    .foregroundStyle(isHovered ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
            }
        }
        .foregroundStyle(isHovered ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(isHovered ? Color.accentColor : .clear)
                .padding(.horizontal, 5)
        )
        .contentShape(Rectangle())
        .onHover { hovering in hoveredID = hovering ? entry.id : (hoveredID == entry.id ? nil : hoveredID) }
        .contextMenu {
            Button("Rename…") { renaming = entry }
            Divider()
            Button("Move Up") { entries.swapAt(index, index - 1) }
                .disabled(index == 0)
            Button("Move Down") { entries.swapAt(index, index + 1) }
                .disabled(index == entries.count - 1)
            Divider()
            Button("Reset Name") { entries[index].title = entry.action.defaultTitle }
                .disabled(entry.title == entry.action.defaultTitle)
            Button("Remove", role: .destructive) { entries.removeAll { $0.id == entry.id } }
        }
    }

    private func shortcut(for action: MenuEntry.Action) -> String? {
        guard let hotKeyAction = action.hotKeyAction,
              let binding = hotKeys.first(where: { $0.action == hotKeyAction }),
              binding.isAssigned
        else { return nil }
        return binding.display
    }

    private func ghostRow(_ title: String, showsSubmenuChevron: Bool) -> some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: 16)
            Text(title)
            Spacer(minLength: 0)
            if showsSubmenuChevron {
                Image(systemName: "chevron.right").font(.caption2)
            }
        }
        .foregroundStyle(.tertiary)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .help("Finder's own items, shown for context")
    }

    private var menuDivider: some View {
        Divider().padding(.horizontal, 10).padding(.vertical, 4)
    }
}

private struct RenameSheet: View {
    @State var title: String
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Menu item name").font(.headline)
            TextField("Name", text: $title)
                .textFieldStyle(.roundedBorder)
                .frame(width: 260)
                .onSubmit(save)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty)
            }
        }
        .padding(20)
    }

    private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() {
        guard !trimmed.isEmpty else { return }
        onSave(trimmed)
        dismiss()
    }
}
