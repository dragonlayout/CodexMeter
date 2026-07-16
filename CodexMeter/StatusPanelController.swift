import AppKit
import Combine
import SwiftUI

@MainActor
final class StatusPanelController: NSObject, NSWindowDelegate {
    var onVisibilityChanged: ((Bool) -> Void)?

    private let appCoordinator: AppCoordinator
    private let onOpenSettings: () -> Void
    private let onOpenAccountResetDetails: (String) -> Void
    private let onQuit: () -> Void
    private let screenPadding: CGFloat = 8
    private var panel: CodexMeterPanel?
    private var hostingView: NSHostingView<StatusPanelView>?
    private weak var anchorButton: NSStatusBarButton?
    private var isClosing = false
    private var cancellables = Set<AnyCancellable>()

    private var panelSize: NSSize {
        StatusPanelView.preferredSize(accountCount: appCoordinator.accountStore.accounts.count)
    }

    init(
        appCoordinator: AppCoordinator,
        onOpenSettings: @escaping () -> Void,
        onOpenAccountResetDetails: @escaping (String) -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appCoordinator = appCoordinator
        self.onOpenSettings = onOpenSettings
        self.onOpenAccountResetDetails = onOpenAccountResetDetails
        self.onQuit = onQuit
        super.init()
        observePreferredSize()
    }

    func toggle(relativeTo button: NSStatusBarButton?) {
        if panel?.isVisible == true {
            close(reason: "toggle")
        } else {
            show(relativeTo: button)
        }
    }

    func show(relativeTo button: NSStatusBarButton?) {
        if let button {
            anchorButton = button
        }

        let panel = panel ?? makePanel()

        if let button = button ?? anchorButton {
            position(panel, relativeTo: button)
        }

        panel.orderFrontRegardless()
        panel.makeKey()
        onVisibilityChanged?(true)
    }

    func close(reason: String) {
        guard !isClosing else {
            return
        }

        isClosing = true
        panel?.orderOut(nil)
        isClosing = false
        onVisibilityChanged?(false)
    }

    func windowDidResignKey(_ notification: Notification) {
        close(reason: "resignKey")
    }

    private func makePanel() -> CodexMeterPanel {
        let panel = CodexMeterPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        let hostingView = NSHostingView(rootView: makeRootView())
        hostingView.wantsLayer = true
        hostingView.layer?.cornerRadius = StatusPanelView.outerCornerRadius
        hostingView.layer?.cornerCurve = .continuous
        hostingView.layer?.masksToBounds = true

        panel.contentView = hostingView
        panel.delegate = self
        panel.isFloatingPanel = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.onCancel = { [weak self] in
            self?.close(reason: "escape")
        }

        self.panel = panel
        self.hostingView = hostingView
        return panel
    }

    private func makeRootView() -> StatusPanelView {
        StatusPanelView(
            appCoordinator: appCoordinator,
            onOpenSettings: { [weak self] in
                self?.close(reason: "openSettings")
                self?.onOpenSettings()
            },
            onOpenAccountResetDetails: { [weak self] accountID in
                self?.close(reason: "openAccountResetDetails")
                self?.onOpenAccountResetDetails(accountID)
            },
            onQuit: onQuit
        )
    }

    private func observePreferredSize() {
        appCoordinator.accountStore.$document
            .map { $0.accounts.count }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                self?.resizePanelIfNeeded()
            }
            .store(in: &cancellables)
    }

    private func resizePanelIfNeeded() {
        guard let panel else {
            return
        }

        if let anchorButton {
            position(panel, relativeTo: anchorButton)
        } else {
            panel.setContentSize(panelSize)
        }
    }

    private func position(_ panel: NSPanel, relativeTo button: NSStatusBarButton) {
        guard let buttonWindow = button.window,
              let screen = buttonWindow.screen ?? NSScreen.main
        else {
            panel.center()
            return
        }

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonRect = buttonWindow.convertToScreen(buttonRectInWindow)
        let visibleFrame = screen.visibleFrame
        let x = min(
            max(buttonRect.midX - panelSize.width / 2, visibleFrame.minX + screenPadding),
            visibleFrame.maxX - panelSize.width - screenPadding
        )
        let y = max(visibleFrame.maxY - panelSize.height, visibleFrame.minY + screenPadding)

        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: panelSize), display: true)
    }
}
