import AppKit

/// What the global shortcuts do: ask Finder what is selected, then the same
/// work the menu rows perform.
@MainActor
enum PathActions {
    static func perform(_ action: HotKeyBinding.Action) {
        let request: PathViewerRequest
        do {
            request = try FinderSelection.current()
        } catch FinderSelection.Failure.nothingSelected {
            ToastCenter.shared.show(
                message: "Nothing selected in Finder",
                symbol: "questionmark.circle.fill",
                tint: .orange
            )
            return
        } catch {
            ToastCenter.shared.show(
                message: "Copy Path needs permission to control Finder",
                detail: "System Settings → Privacy & Security → Automation",
                symbol: "lock.circle.fill",
                tint: .orange
            )
            return
        }

        switch action {
        case .viewPath:
            PathViewerController.shared.toggle(request)
        case .copyAbsolute:
            copy(.item, .absolute, from: request)
        case .copyRelative:
            copy(.item, .relative, from: request)
        }
    }

    static func copy(_ target: PathTarget, _ form: PathForm, from request: PathViewerRequest) {
        let options = SharedSettings.shared.load()
        let text = PathFormatter.text(
            for: target,
            form: form,
            urls: request.urls,
            enclosingFolder: request.base,
            options: options
        )
        guard !text.isEmpty else { return }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        guard options.showsToast else { return }
        ToastCenter.shared.show(message: "Copied", detail: text.components(separatedBy: .newlines).first)
    }
}
