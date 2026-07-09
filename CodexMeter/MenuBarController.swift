import AppKit
import Combine

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let statsMenuBar: CodexStatsMenuBar
    private let appCoordinator: AppCoordinator
    private let panelController: StatusPanelController
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void
    private var cancellables = Set<AnyCancellable>()

    init(
        appCoordinator: AppCoordinator,
        panelController: StatusPanelController,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.appCoordinator = appCoordinator
        self.panelController = panelController
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        self.statusItem = statusItem
        self.statsMenuBar = CodexStatsMenuBar(statusItem: statusItem)
        super.init()
        configureStatusItem()
        observeDisplayChanges()
        updateStatusItem()
    }

    func setPanelVisible(_ isVisible: Bool) {
        statusItem.button?.state = isVisible ? .on : .off
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else {
            return
        }

        button.toolTip = "CodexMeter"
        button.setAccessibilityLabel("CodexMeter")
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        statsMenuBar.clickHandler = { [weak self] event in
            self?.handleStatusItemEvent(event)
        }
    }

    private func observeDisplayChanges() {
        let update: () -> Void = { [weak self] in
            Task { @MainActor [weak self] in
                self?.updateStatusItem()
            }
        }

        appCoordinator.menuBarDisplayStore.$configuration
            .sink { _ in update() }
            .store(in: &cancellables)

        appCoordinator.accountStore.$document
            .sink { _ in update() }
            .store(in: &cancellables)

        appCoordinator.quotaStore.$snapshot
            .sink { _ in update() }
            .store(in: &cancellables)

        appCoordinator.$isRefreshingQuota
            .sink { _ in update() }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .codexStatsWidgetSettingsDidChange)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.statsMenuBar.invalidateWidgets()
                    self?.updateStatusItem()
                }
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem() {
        guard let button = statusItem.button else {
            return
        }

        let snapshot = MenuBarDisplaySnapshot(
            activeAccount: appCoordinator.accountStore.activeAccount,
            quota: appCoordinator.quotaStore.snapshot,
            usage: appCoordinator.usageStore.summary,
            isRefreshingQuota: appCoordinator.isRefreshingQuota,
            latestRefreshDate: appCoordinator.quotaStore.snapshot.lastRefreshDate
        )
        let render = appCoordinator.menuBarDisplayStore.render(snapshot: snapshot)
        let data = CodexStatsWidgetData(render: render)

        button.image = NSImage()
        button.imagePosition = .imageOnly
        button.title = ""
        statsMenuBar.setModules(render.modules)
        statsMenuBar.update(data: data)

        button.toolTip = render.tooltip
        button.setAccessibilityLabel(render.title.isEmpty ? "CodexMeter" : "CodexMeter \(render.title)")
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        handleStatusItemEvent(NSApp.currentEvent)
    }

    private func handleStatusItemEvent(_ event: NSEvent?) {
        switch event?.type {
        case .rightMouseUp, .rightMouseDown:
            showContextMenu()
        default:
            panelController.toggle(relativeTo: statusItem.button)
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

        let refreshTitle = appCoordinator.quotaRefreshSettingsStore.configuration.manualScope.refreshMenuTitle
        let refreshItem = NSMenuItem(title: refreshTitle, action: #selector(refresh), keyEquivalent: "r")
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
