import AppKit
import Combine
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate, NSToolbarDelegate {
    nonisolated static let windowIdentifier = "codexmeter-settings-window"

    private enum ToolbarID {
        static let toolbar = "codexmeter-settings-toolbar"
        static let sidebarSeparator = NSToolbarItem.Identifier("codexmeter-settings-sidebar-separator")
        static let toggleButton = NSToolbarItem.Identifier("toggleButton")
    }

    private let appCoordinator: AppCoordinator
    private let viewState = SettingsViewState()
    private var window: NSWindow?
    private weak var splitViewController: SettingsSplitViewController?
    private var toggleButton: NSControl?
    private var activeModuleID: MenuBarDisplayModuleID?
    private var pageTitleObservation: AnyCancellable?
    private var displayConfigurationObservation: AnyCancellable?

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        super.init()

        pageTitleObservation = viewState.$selectedDestination.sink { [weak self] destination in
            Task { @MainActor [weak self] in
                self?.updateWindowTitle(destination.title)
                self?.updateModuleToggle(for: destination)
            }
        }

        displayConfigurationObservation = appCoordinator.menuBarDisplayStore.$configuration.sink { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncModuleToggleState()
            }
        }
    }

    func show() {
        if let window {
            bringToFront(window)
            return
        }

        let splitViewController = SettingsSplitViewController(
            appCoordinator: appCoordinator,
            viewState: viewState
        )
        self.splitViewController = splitViewController

        let newWindow = NSWindow(contentViewController: splitViewController)
        newWindow.title = viewState.selectedDestination.title
        newWindow.identifier = NSUserInterfaceItemIdentifier(Self.windowIdentifier)
        newWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        newWindow.titleVisibility = .visible
        newWindow.titlebarAppearsTransparent = false
        newWindow.toolbar = makeToolbar()
        newWindow.toolbarStyle = .unified
        newWindow.isMovableByWindowBackground = true
        newWindow.collectionBehavior.insert(.moveToActiveSpace)
        newWindow.minSize = NSSize(width: 720, height: 480)
        newWindow.setContentSize(NSSize(width: 760, height: 580))
        newWindow.center()
        newWindow.delegate = self
        newWindow.isReleasedWhenClosed = false

        window = newWindow

        bringToFront(newWindow)
    }

    func hide() {
        window?.close()
        window = nil
    }

    func windowWillClose(_ notification: Notification) {
        splitViewController = nil
        window = nil
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            ToolbarID.sidebarSeparator,
            .flexibleSpace,
            ToolbarID.toggleButton
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar) + [.space]
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        switch itemIdentifier {
        case ToolbarID.sidebarSeparator:
            return trackingSeparatorToolbarItem(identifier: itemIdentifier, dividerIndex: 0)

        case ToolbarID.toggleButton:
            let switchButton = NSSwitch()
            switchButton.state = .on
            switchButton.action = #selector(toggleEnable)
            switchButton.target = self
            switchButton.controlSize = .small
            toggleButton = switchButton

            let toolbarItem = NSToolbarItem(itemIdentifier: itemIdentifier)
            toolbarItem.toolTip = localizedString("Toggle the module")
            toolbarItem.view = switchButton
            toolbarItem.isBordered = false

            updateModuleToggle(for: viewState.selectedDestination)

            return toolbarItem

        default:
            return nil
        }
    }

    private func bringToFront(_ window: NSWindow) {
        window.collectionBehavior.insert(.moveToActiveSpace)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            guard let frontmostApplication = NSWorkspace.shared.frontmostApplication else {
                NSRunningApplication.current.activate()
                return
            }

            NSRunningApplication.current.activate(from: frontmostApplication)
        }
    }

    private func makeToolbar() -> NSToolbar {
        let toolbar = NSToolbar(identifier: ToolbarID.toolbar)
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        return toolbar
    }

    private func trackingSeparatorToolbarItem(
        identifier: NSToolbarItem.Identifier,
        dividerIndex: Int
    ) -> NSToolbarItem? {
        guard let splitView = splitViewController?.splitView else {
            return nil
        }

        return NSTrackingSeparatorToolbarItem(
            identifier: identifier,
            splitView: splitView,
            dividerIndex: dividerIndex
        )
    }

    private func updateWindowTitle(_ title: String) {
        window?.title = title
        window?.toolbar?.validateVisibleItems()
    }

    private func updateModuleToggle(for destination: SettingsDestination) {
        if case let .module(moduleID) = destination {
            activeModuleID = moduleID
            toggleButton?.isHidden = false
            syncModuleToggleState()
        } else {
            activeModuleID = nil
            toggleButton?.isHidden = true
        }
    }

    private func syncModuleToggleState() {
        guard let activeModuleID else {
            return
        }

        let module = appCoordinator.menuBarDisplayStore.configuration.module(activeModuleID)
        toggleNSControlState(toggleButton, state: module.isEnabled ? .on : .off)
    }

    @objc private func toggleEnable(_ sender: NSControl) {
        guard let activeModuleID else {
            return
        }

        appCoordinator.menuBarDisplayStore.setModule(activeModuleID, enabled: controlState(sender))
    }
}

@MainActor
final class SettingsSplitViewController: NSSplitViewController {
    private let appCoordinator: AppCoordinator
    private let viewState: SettingsViewState
    private var didSetInitialSplitPosition = false

    init(appCoordinator: AppCoordinator, viewState: SettingsViewState) {
        self.appCoordinator = appCoordinator
        self.viewState = viewState
        super.init(nibName: nil, bundle: nil)
        configureSplitViewItems()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        splitView.isVertical = true
        splitView.dividerStyle = .thin
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        setInitialSplitPositionIfNeeded()
    }

    private func configureSplitViewItems() {
        let sidebarController = NSHostingController(
            rootView: SettingsSidebarPane(
                viewState: viewState,
                displayStore: appCoordinator.menuBarDisplayStore
            )
        )
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarController)
        sidebarItem.minimumThickness = 180
        sidebarItem.maximumThickness = 220
        sidebarItem.canCollapse = false
        sidebarItem.allowsFullHeightLayout = true
        sidebarItem.titlebarSeparatorStyle = .automatic

        let detailController = NSHostingController(
            rootView: SettingsDetailPane(appCoordinator: appCoordinator, viewState: viewState)
        )
        let detailItem = NSSplitViewItem(contentListWithViewController: detailController)
        detailItem.minimumThickness = 420
        if #available(macOS 26.0, *) {
            detailItem.automaticallyAdjustsSafeAreaInsets = true
        }

        addSplitViewItem(sidebarItem)
        addSplitViewItem(detailItem)
    }

    private func setInitialSplitPositionIfNeeded() {
        guard !didSetInitialSplitPosition,
              splitView.arrangedSubviews.count == 2,
              splitView.bounds.width > 0
        else {
            return
        }

        didSetInitialSplitPosition = true
        splitView.setPosition(180, ofDividerAt: 0)
    }
}
