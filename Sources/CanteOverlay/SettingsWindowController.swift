import AppKit
import CanteCore
import Foundation

final class SettingsWindowController: NSWindowController {
    private var closeActionPopUp: NSPopUpButton?
    private var launchAtLoginCheckbox: NSButton?
    private var statusLabel: NSTextField?

    private let launchAgentManager: LaunchAgentManager
    private var currentConfig: OverlayConfig
    private let onCloseActionChanged: (OverlayCloseAction) -> Void

    init(
        config: OverlayConfig,
        launchAgentManager: LaunchAgentManager,
        onCloseActionChanged: @escaping (OverlayCloseAction) -> Void
    ) {
        self.currentConfig = config
        self.launchAgentManager = launchAgentManager
        self.onCloseActionChanged = onCloseActionChanged

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 185),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Cante Settings"
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        buildUI(in: window)
        refresh(config: config)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showAndFocus(config: OverlayConfig) {
        refresh(config: config)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func refresh(config: OverlayConfig) {
        self.currentConfig = config

        if let popUp = closeActionPopUp,
           let idx = OverlayCloseAction.allCases.firstIndex(of: config.closeAction) {
            popUp.selectItem(at: idx)
        }

        launchAtLoginCheckbox?.state = launchAgentManager.isEnabled ? .on : .off
        statusLabel?.stringValue = ""
    }

    private func buildUI(in window: NSWindow) {
        let contentView = NSView()
        contentView.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = contentView

        let closeTitle = NSTextField(labelWithString: "Overlay close button (×):")
        closeTitle.font = .systemFont(ofSize: 13, weight: .medium)

        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        for action in OverlayCloseAction.allCases {
            popUp.addItem(withTitle: action.displayName)
        }
        popUp.target = self
        popUp.action = #selector(closeActionSelected(_:))
        self.closeActionPopUp = popUp

        let closeRow = NSStackView(views: [closeTitle, popUp])
        closeRow.orientation = .vertical
        closeRow.alignment = .leading
        closeRow.spacing = 6

        let checkbox = NSButton(
            checkboxWithTitle: "Start Cante at login",
            target: self,
            action: #selector(launchAtLoginToggled(_:))
        )
        self.launchAtLoginCheckbox = checkbox

        let loginHint = NSTextField(wrappingLabelWithString: "Installs a user LaunchAgent at ~/Library/LaunchAgents/com.squiter.cante.plist.")
        loginHint.font = .systemFont(ofSize: 11)
        loginHint.textColor = .secondaryLabelColor

        let loginStack = NSStackView(views: [checkbox, loginHint])
        loginStack.orientation = .vertical
        loginStack.alignment = .leading
        loginStack.spacing = 4

        let status = NSTextField(labelWithString: "")
        status.font = .systemFont(ofSize: 11)
        status.textColor = .systemRed
        self.statusLabel = status

        let rootStack = NSStackView(views: [closeRow, loginStack, status])
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 16
        rootStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            rootStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            rootStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            rootStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -16),
            popUp.widthAnchor.constraint(equalTo: rootStack.widthAnchor)
        ])
    }

    @objc private func closeActionSelected(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard OverlayCloseAction.allCases.indices.contains(index) else {
            return
        }

        let selected = OverlayCloseAction.allCases[index]
        currentConfig.closeAction = selected
        statusLabel?.stringValue = ""
        onCloseActionChanged(selected)
    }

    @objc private func launchAtLoginToggled(_ sender: NSButton) {
        let enabled = sender.state == .on
        do {
            try launchAgentManager.setEnabled(enabled)
            statusLabel?.stringValue = ""
        } catch {
            sender.state = launchAgentManager.isEnabled ? .on : .off
            statusLabel?.stringValue = error.localizedDescription
        }
    }
}
