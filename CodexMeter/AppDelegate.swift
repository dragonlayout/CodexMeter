import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var appCoordinator: AppCoordinator?
    private var menuBarController: MenuBarController?
    private var statusPanelController: StatusPanelController?
    private var settingsWindowController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let appCoordinator = AppCoordinator()
        self.appCoordinator = appCoordinator

        let settingsWindowController = SettingsWindowController(appCoordinator: appCoordinator)
        self.settingsWindowController = settingsWindowController

        let statusPanelController = StatusPanelController(
            appCoordinator: appCoordinator,
            onOpenSettings: { [weak settingsWindowController] in
                settingsWindowController?.show()
            },
            onOpenAccountResetDetails: { [weak settingsWindowController] accountID in
                settingsWindowController?.showAccountResetDetails(accountID: accountID)
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        self.statusPanelController = statusPanelController

        let menuBarController = MenuBarController(
            appCoordinator: appCoordinator,
            panelController: statusPanelController,
            onOpenSettings: { [weak statusPanelController, weak settingsWindowController] in
                statusPanelController?.close(reason: "openSettings")
                settingsWindowController?.show()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        self.menuBarController = menuBarController

        statusPanelController.onVisibilityChanged = { [weak menuBarController] isVisible in
            menuBarController?.setPanelVisible(isVisible)
        }

        appCoordinator.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindowController?.show()
        return false
    }

    func openSettingsFromCommand() {
        statusPanelController?.close(reason: "openSettingsCommand")
        settingsWindowController?.show()
    }
}
