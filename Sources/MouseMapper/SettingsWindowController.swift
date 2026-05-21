import AppKit

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let settingsViewController: SettingsViewController
    var onClose: (() -> Void)?

    init(store: SettingsStore, eventTapManager: EventTapManager) {
        settingsViewController = SettingsViewController(store: store, eventTapManager: eventTapManager)
        let window = NSWindow(contentViewController: settingsViewController)
        window.title = "鼠标按钮映射"
        window.setContentSize(NSSize(width: 560, height: 440))
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refreshPermissions() {
        settingsViewController.rebuild()
    }

    func windowWillClose(_ notification: Notification) {
        settingsViewController.cancelTransientCapture()
        onClose?()
    }
}

final class SettingsViewController: NSViewController {
    private let store: SettingsStore
    private let eventTapManager: EventTapManager
    private let keyboardCaptureManager = KeyboardCaptureManager()
    private let rootStack = NSStackView()

    init(store: SettingsStore, eventTapManager: EventTapManager) {
        self.store = store
        self.eventTapManager = eventTapManager
        super.init(nibName: nil, bundle: nil)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(settingsChanged),
            name: SettingsStore.changedNotification,
            object: store
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false

        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 18
        rootStack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rootStack.topAnchor.constraint(equalTo: view.topAnchor),
            rootStack.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor)
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        rebuild()
    }

    @objc private func settingsChanged() {
        rebuild()
    }

    func rebuild() {
        rootStack.arrangedSubviews.forEach { view in
            rootStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if PermissionManager.isTrusted {
            buildSettingsView()
        } else {
            buildPermissionView()
        }
    }

    func cancelTransientCapture() {
        keyboardCaptureManager.stop()
        eventTapManager.cancelCapture()
    }

    private func buildPermissionView() {
        let title = NSTextField(labelWithString: "需要授权后才能监听鼠标按钮")
        title.font = .systemFont(ofSize: 20, weight: .semibold)

        let body = NSTextField(wrappingLabelWithString: "请在系统设置中允许本工具使用辅助功能。授权后回到这里重新检查。")
        body.textColor = .secondaryLabelColor

        let requestButton = NSButton(title: "去授权", target: self, action: #selector(requestPermission))
        requestButton.bezelStyle = .rounded

        let checkButton = NSButton(title: "重新检查", target: self, action: #selector(checkPermission))
        checkButton.bezelStyle = .rounded

        rootStack.addArrangedSubview(title)
        rootStack.addArrangedSubview(body)
        rootStack.addArrangedSubview(horizontalStack([requestButton, checkButton], spacing: 10))
    }

    private func buildSettingsView() {
        let title = NSTextField(labelWithString: "鼠标按钮映射")
        title.font = .systemFont(ofSize: 22, weight: .semibold)

        let globalToggle = NSButton(
            checkboxWithTitle: "启用映射",
            target: self,
            action: #selector(toggleGlobalEnabled(_:))
        )
        globalToggle.state = store.settings.isGloballyEnabled ? .on : .off

        let loginToggle = NSButton(
            checkboxWithTitle: "登录时自动启动",
            target: self,
            action: #selector(toggleLaunchAtLogin(_:))
        )
        loginToggle.state = store.settings.launchAtLogin ? .on : .off

        let addButton = NSButton(title: "新增映射", target: self, action: #selector(addMapping))
        addButton.bezelStyle = .rounded

        rootStack.addArrangedSubview(title)
        rootStack.addArrangedSubview(horizontalStack([globalToggle, loginToggle, addButton], spacing: 16))

        let mappings = store.settings.mappings
        if mappings.isEmpty {
            let empty = NSTextField(wrappingLabelWithString: "还没有映射。点击“新增映射”，再按一下鼠标侧键。")
            empty.textColor = .secondaryLabelColor
            rootStack.addArrangedSubview(empty)
        } else {
            let list = NSStackView()
            list.orientation = .vertical
            list.alignment = .leading
            list.spacing = 10
            list.translatesAutoresizingMaskIntoConstraints = false

            for mapping in mappings {
                list.addArrangedSubview(row(for: mapping))
            }
            rootStack.addArrangedSubview(list)
            list.widthAnchor.constraint(equalTo: rootStack.widthAnchor, constant: -48).isActive = true
        }
    }

    private func row(for mapping: ButtonMapping) -> NSView {
        let container = NSStackView()
        container.orientation = .horizontal
        container.alignment = .centerY
        container.spacing = 12
        container.translatesAutoresizingMaskIntoConstraints = false

        let enabled = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleMapping(_:)))
        enabled.state = mapping.isEnabled ? .on : .off
        enabled.identifier = NSUserInterfaceItemIdentifier(mapping.id.uuidString)

        let buttonLabel = NSTextField(labelWithString: mapping.buttonName)
        buttonLabel.font = .systemFont(ofSize: 14, weight: .medium)
        buttonLabel.widthAnchor.constraint(equalToConstant: 88).isActive = true

        let shortcutLabel = NSTextField(labelWithString: mapping.shortcut?.displayName ?? "未设置快捷键")
        shortcutLabel.textColor = mapping.shortcut == nil ? .secondaryLabelColor : .labelColor
        shortcutLabel.widthAnchor.constraint(equalToConstant: 150).isActive = true

        let recordButton = NSButton(title: "录入快捷键", target: self, action: #selector(recordShortcut(_:)))
        recordButton.identifier = NSUserInterfaceItemIdentifier(mapping.id.uuidString)
        recordButton.bezelStyle = .rounded

        let recaptureButton = NSButton(title: "重选按钮", target: self, action: #selector(recaptureButton(_:)))
        recaptureButton.identifier = NSUserInterfaceItemIdentifier(mapping.id.uuidString)
        recaptureButton.bezelStyle = .rounded

        let deleteButton = NSButton(title: "删除", target: self, action: #selector(deleteMapping(_:)))
        deleteButton.identifier = NSUserInterfaceItemIdentifier(mapping.id.uuidString)
        deleteButton.bezelStyle = .rounded

        container.addArrangedSubview(enabled)
        container.addArrangedSubview(buttonLabel)
        container.addArrangedSubview(shortcutLabel)
        container.addArrangedSubview(recordButton)
        container.addArrangedSubview(recaptureButton)
        container.addArrangedSubview(deleteButton)
        return container
    }

    private func horizontalStack(_ views: [NSView], spacing: CGFloat) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = spacing
        return stack
    }

    @objc private func requestPermission() {
        PermissionManager.requestTrustPrompt()
        PermissionManager.openPrivacySettings()
    }

    @objc private func checkPermission() {
        rebuild()
        if PermissionManager.isTrusted {
            eventTapManager.start()
        }
    }

    @objc private func toggleGlobalEnabled(_ sender: NSButton) {
        store.update { $0.isGloballyEnabled = sender.state == .on }
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSButton) {
        let enabled = sender.state == .on
        store.update { $0.launchAtLogin = enabled }
        try? LoginItemManager.setEnabled(enabled)
    }

    @objc private func toggleMapping(_ sender: NSButton) {
        guard let id = uuid(from: sender) else { return }
        store.update { settings in
            guard let index = settings.mappings.firstIndex(where: { $0.id == id }) else { return }
            settings.mappings[index].isEnabled = sender.state == .on
        }
    }

    @objc private func addMapping() {
        presentButtonCapture(existingID: nil)
    }

    @objc private func recaptureButton(_ sender: NSButton) {
        guard let id = uuid(from: sender) else { return }
        presentButtonCapture(existingID: id)
    }

    @objc private func recordShortcut(_ sender: NSButton) {
        guard let id = uuid(from: sender), let window = view.window else { return }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 160), styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "录入快捷键"

        let recorder = ShortcutRecorderView(frame: NSRect(x: 24, y: 36, width: 312, height: 80))
        panel.contentView = recorder

        window.beginSheet(panel) { [weak self] _ in
            self?.keyboardCaptureManager.stop()
        }

        let didStart = keyboardCaptureManager.start(
            onRecord: { [weak self, weak panel] shortcut in
                self?.store.update { settings in
                    guard let index = settings.mappings.firstIndex(where: { $0.id == id }) else { return }
                    settings.mappings[index].shortcut = shortcut
                }
                if let panel {
                    window.endSheet(panel)
                }
            },
            onCancel: { [weak panel] in
                if let panel {
                    window.endSheet(panel)
                }
            }
        )

        if !didStart {
            recorder.setStatus("无法开始录入，请检查辅助功能和输入监控权限")
        }
    }

    @objc private func deleteMapping(_ sender: NSButton) {
        guard let id = uuid(from: sender) else { return }
        store.update { settings in
            settings.mappings.removeAll { $0.id == id }
        }
    }

    private func presentButtonCapture(existingID: UUID?) {
        guard let window = view.window else { return }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 150), styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "选择鼠标按钮"

        let label = NSTextField(wrappingLabelWithString: "请按下要映射的鼠标额外按钮。左键、右键、中键不会被记录。")
        label.alignment = .center
        label.frame = NSRect(x: 28, y: 60, width: 304, height: 52)

        let cancel = NSButton(title: "取消", target: self, action: #selector(cancelButtonCapture(_:)))
        cancel.frame = NSRect(x: 140, y: 18, width: 80, height: 28)
        cancel.bezelStyle = .rounded

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 360, height: 150))
        content.addSubview(label)
        content.addSubview(cancel)
        panel.contentView = content

        eventTapManager.beginCapture { [weak self, weak panel] buttonNumber in
            guard let self else { return }
            self.store.update { settings in
                if let existingID, let index = settings.mappings.firstIndex(where: { $0.id == existingID }) {
                    settings.mappings[index].buttonNumber = buttonNumber
                    settings.mappings[index].buttonName = "按钮 \(buttonNumber)"
                } else {
                    if let index = settings.mappings.firstIndex(where: { $0.buttonNumber == buttonNumber }) {
                        settings.mappings[index].isEnabled = true
                    } else {
                        settings.mappings.append(ButtonMapping(buttonNumber: buttonNumber))
                    }
                }
            }
            if let panel {
                window.endSheet(panel)
            }
        }

        window.beginSheet(panel) { [weak self] _ in
            self?.eventTapManager.cancelCapture()
        }
    }

    @objc private func cancelButtonCapture(_ sender: NSButton) {
        eventTapManager.cancelCapture()
        if let panel = sender.window, let parent = panel.sheetParent {
            parent.endSheet(panel)
        }
    }

    private func uuid(from sender: NSButton) -> UUID? {
        guard let raw = sender.identifier?.rawValue else { return nil }
        return UUID(uuidString: raw)
    }
}
