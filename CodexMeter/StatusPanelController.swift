import AppKit
import SwiftUI

@MainActor
final class StatusPanelController: NSObject, NSWindowDelegate {
    var onVisibilityChanged: ((Bool) -> Void)?

    private let appCoordinator: AppCoordinator
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void
    private let panelSize = NSSize(width: 380, height: 520)
    private let screenPadding: CGFloat = 8
    private var panel: CodexMeterPanel?
    private var hostingView: NSHostingView<StatusPanelView>?
    private weak var anchorButton: NSStatusBarButton?
    private var isClosing = false

    init(
        appCoordinator: AppCoordinator,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appCoordinator = appCoordinator
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        super.init()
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
        refreshRootView()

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
        hostingView.layer?.cornerRadius = 8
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

    private func refreshRootView() {
        hostingView?.rootView = makeRootView()
    }

    private func makeRootView() -> StatusPanelView {
        StatusPanelView(
            appCoordinator: appCoordinator,
            onOpenSettings: { [weak self] in
                self?.close(reason: "openSettings")
                self?.onOpenSettings()
            },
            onQuit: onQuit
        )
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
        let y = max(
            visibleFrame.minY + screenPadding,
            buttonRect.minY - panelSize.height - screenPadding
        )

        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: panelSize), display: true)
    }
}
