import AppKit

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let appCoordinator: AppCoordinator
    private let panelController: StatusPanelController
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    init(
        appCoordinator: AppCoordinator,
        panelController: StatusPanelController,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appCoordinator = appCoordinator
        self.panelController = panelController
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        configureStatusItem()
    }

    func setPanelVisible(_ isVisible: Bool) {
        statusItem.button?.state = isVisible ? .on : .off
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else {
            return
        }

        button.image = makeStatusImage()
        button.toolTip = "CodexMeter"
        button.setAccessibilityLabel("CodexMeter")
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func makeStatusImage() -> NSImage {
        let image = NSImage(systemSymbolName: "chart.bar.xaxis", accessibilityDescription: "CodexMeter")
            ?? NSImage(systemSymbolName: "terminal", accessibilityDescription: "CodexMeter")
            ?? makeFallbackImage()
        image.isTemplate = true
        return image
    }

    private func makeFallbackImage() -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.labelColor.setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 3, dy: 3), xRadius: 3, yRadius: 3).fill()
            return true
        }
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        switch NSApp.currentEvent?.type {
        case .rightMouseUp:
            showContextMenu()
        default:
            panelController.toggle(relativeTo: sender)
        }
    }

    @objc private func openPanel() {
        panelController.show(relativeTo: statusItem.button)
    }

    @objc private func addAccount() {
        panelController.close(reason: "addAccountFromMenu")
        appCoordinator.addAccountWithOAuth()
    }

    @objc private func importCurrentAuth() {
        appCoordinator.importCurrentCodexAuth()
    }

    @objc private func refresh() {
        appCoordinator.refreshQuotaState()
    }

    @objc private func openSettings() {
        onOpenSettings()
    }

    @objc private func quit() {
        onQuit()
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Open CodexMeter", action: #selector(openPanel), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let addItem = NSMenuItem(title: "Add Account...", action: #selector(addAccount), keyEquivalent: "")
        addItem.target = self
        menu.addItem(addItem)

        let importItem = NSMenuItem(title: "Import Current auth.json", action: #selector(importCurrentAuth), keyEquivalent: "")
        importItem.target = self
        menu.addItem(importItem)

        let refreshItem = NSMenuItem(title: "Refresh", action: #selector(refresh), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        settingsItem.keyEquivalentModifierMask = .command
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit CodexMeter", action: #selector(quit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }
}
