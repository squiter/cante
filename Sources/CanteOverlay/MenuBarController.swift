import AppKit
import CanteCore
import Foundation

final class MenuBarController: NSObject, NSMenuDelegate {
    struct Callbacks {
        let isOverlayVisible: () -> Bool
        let currentConfig: () -> OverlayConfig
        let toggleOverlay: () -> Void
        let centerHorizontally: () -> Void
        let selectTheme: (OverlayTheme) -> Void
        let selectSize: (OverlaySize) -> Void
        let toggleSingleLine: () -> Void
        let toggleTextShadow: () -> Void
        let toggleClickThrough: () -> Void
        let clearCache: () -> Void
        let openSettings: () -> Void
        let quit: () -> Void
    }

    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let callbacks: Callbacks

    private var toggleOverlayItem: NSMenuItem?
    private var themeItems: [OverlayTheme: NSMenuItem] = [:]
    private var sizeItems: [OverlaySize: NSMenuItem] = [:]
    private var singleLineItem: NSMenuItem?
    private var textShadowItem: NSMenuItem?
    private var clickThroughItem: NSMenuItem?

    init(callbacks: Callbacks) {
        self.callbacks = callbacks
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        configureStatusButton()
        buildMenu()
        syncMenuState()
    }

    func syncMenuState() {
        let visible = callbacks.isOverlayVisible()
        let config = callbacks.currentConfig()

        toggleOverlayItem?.title = visible ? "Hide Overlay" : "Show Overlay"
        updateStatusButtonAppearance(overlayVisible: visible)

        for (theme, item) in themeItems {
            item.state = (config.theme == theme) ? .on : .off
        }

        for (size, item) in sizeItems {
            item.state = (config.size == size) ? .on : .off
        }

        singleLineItem?.state = config.singleLine ? .on : .off
        textShadowItem?.state = (config.textShadow || config.theme.forcesTextShadow) ? .on : .off
        textShadowItem?.isEnabled = !config.theme.forcesTextShadow
        clickThroughItem?.state = config.clickThrough ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) {
        syncMenuState()
    }

    private func configureStatusButton() {
        guard let button = statusItem.button else {
            return
        }

        if let symbol = NSImage(systemSymbolName: "music.note", accessibilityDescription: "Cante") {
            symbol.isTemplate = true
            button.image = symbol
        } else {
            button.title = "♪"
        }
        button.toolTip = "Cante"
    }

    private func updateStatusButtonAppearance(overlayVisible: Bool) {
        statusItem.button?.appearsDisabled = !overlayVisible
    }

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        let toggleItem = NSMenuItem(
            title: "Hide Overlay",
            action: #selector(handleToggleOverlay),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)
        self.toggleOverlayItem = toggleItem

        let centerItem = NSMenuItem(
            title: "Center Horizontally",
            action: #selector(handleCenterHorizontally),
            keyEquivalent: ""
        )
        centerItem.target = self
        menu.addItem(centerItem)

        menu.addItem(.separator())

        let themeParent = NSMenuItem(title: "Theme", action: nil, keyEquivalent: "")
        let themeMenu = NSMenu(title: "Theme")
        for theme in OverlayTheme.allCases {
            let item = NSMenuItem(
                title: theme.displayName,
                action: #selector(handleSelectTheme(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = theme.rawValue
            themeMenu.addItem(item)
            themeItems[theme] = item
        }
        themeParent.submenu = themeMenu
        menu.addItem(themeParent)

        let sizeParent = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu(title: "Size")
        for size in OverlaySize.allCases {
            let item = NSMenuItem(
                title: size.displayName,
                action: #selector(handleSelectSize(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = size.rawValue
            sizeMenu.addItem(item)
            sizeItems[size] = item
        }
        sizeParent.submenu = sizeMenu
        menu.addItem(sizeParent)

        menu.addItem(.separator())

        let singleLine = NSMenuItem(
            title: "Single-Line Mode",
            action: #selector(handleToggleSingleLine),
            keyEquivalent: ""
        )
        singleLine.target = self
        menu.addItem(singleLine)
        self.singleLineItem = singleLine

        let textShadow = NSMenuItem(
            title: "Text Shadow",
            action: #selector(handleToggleTextShadow),
            keyEquivalent: ""
        )
        textShadow.target = self
        menu.addItem(textShadow)
        self.textShadowItem = textShadow

        let clickThrough = NSMenuItem(
            title: "Click-Through",
            action: #selector(handleToggleClickThrough),
            keyEquivalent: ""
        )
        clickThrough.target = self
        menu.addItem(clickThrough)
        self.clickThroughItem = clickThrough

        menu.addItem(.separator())

        let clearCacheItem = NSMenuItem(
            title: "Clear Lyrics Cache",
            action: #selector(handleClearCache),
            keyEquivalent: ""
        )
        clearCacheItem.target = self
        menu.addItem(clearCacheItem)

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(handleOpenSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Cante",
            action: #selector(handleQuit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func handleToggleOverlay() {
        callbacks.toggleOverlay()
    }

    @objc private func handleCenterHorizontally() {
        callbacks.centerHorizontally()
    }

    @objc private func handleSelectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let theme = OverlayTheme(rawValue: raw) else {
            return
        }
        callbacks.selectTheme(theme)
    }

    @objc private func handleSelectSize(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let size = OverlaySize(rawValue: raw) else {
            return
        }
        callbacks.selectSize(size)
    }

    @objc private func handleToggleSingleLine() {
        callbacks.toggleSingleLine()
    }

    @objc private func handleToggleTextShadow() {
        callbacks.toggleTextShadow()
    }

    @objc private func handleToggleClickThrough() {
        callbacks.toggleClickThrough()
    }

    @objc private func handleClearCache() {
        callbacks.clearCache()
    }

    @objc private func handleOpenSettings() {
        callbacks.openSettings()
    }

    @objc private func handleQuit() {
        callbacks.quit()
    }
}
