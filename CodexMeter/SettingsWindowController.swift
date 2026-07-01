import AppKit
import Combine
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let appCoordinator: AppCoordinator
    private let viewState = SettingsViewState()
    private var window: NSWindow?
    private var titleObservation: AnyCancellable?

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        super.init()

        titleObservation = viewState.$selectedPage.sink { [weak self] page in
            self?.window?.title = page.rawValue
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
        let newWindow = NSWindow(contentViewController: splitViewController)
        newWindow.title = viewState.selectedPage.rawValue
        newWindow.identifier = NSUserInterfaceItemIdentifier("codexmeter-settings-window")
        newWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        newWindow.titleVisibility = .visible
        newWindow.titlebarAppearsTransparent = false
        newWindow.isMovableByWindowBackground = true
        newWindow.collectionBehavior.insert(.moveToActiveSpace)
        newWindow.minSize = NSSize(width: 660, height: 500)
        newWindow.setContentSize(NSSize(width: 760, height: 600))
        newWindow.center()
        newWindow.delegate = self
        newWindow.isReleasedWhenClosed = false
        window = newWindow
        bringToFront(newWindow)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }

    private func bringToFront(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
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
            rootView: SettingsSidebarPane(viewState: viewState)
        )
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarController)
        sidebarItem.minimumThickness = 190
        sidebarItem.maximumThickness = 240
        sidebarItem.canCollapse = false

        let detailController = NSHostingController(
            rootView: SettingsDetailPane(appCoordinator: appCoordinator, viewState: viewState)
        )
        let detailItem = NSSplitViewItem(contentListWithViewController: detailController)
        detailItem.minimumThickness = 440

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
        splitView.setPosition(210, ofDividerAt: 0)
    }
}
