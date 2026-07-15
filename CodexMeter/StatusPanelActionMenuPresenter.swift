import AppKit
import SwiftUI

enum StatusPanelActionMenuPlacement {
    case above
    case below
    case panelFooterTopTrailing
}

enum StatusPanelActionRole {
    case normal
    case destructive
}

struct StatusPanelActionItem: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let role: StatusPanelActionRole
    let isEnabled: Bool
    let startsGroup: Bool
    let action: @MainActor () -> Void

    init(
        id: String,
        title: String,
        systemImage: String,
        role: StatusPanelActionRole = .normal,
        isEnabled: Bool = true,
        startsGroup: Bool = false,
        action: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.isEnabled = isEnabled
        self.startsGroup = startsGroup
        self.action = action
    }
}

struct StatusPanelActionMenuPresenter: NSViewRepresentable {
    @Binding var isPresented: Bool
    let items: [StatusPanelActionItem]
    var placement: StatusPanelActionMenuPlacement = .below

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        let view = StatusPanelActionMenuAnchorView(frame: .zero)
        context.coordinator.anchorView = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.anchorView = nsView

        if isPresented {
            context.coordinator.present()
        } else {
            context.coordinator.dismiss()
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSMenuDelegate {
        var parent: StatusPanelActionMenuPresenter
        weak var anchorView: NSView?

        private var presentedMenu: NSMenu?
        private var presentationTask: Task<Void, Never>?
        private var items: [StatusPanelActionItem] = []

        init(parent: StatusPanelActionMenuPresenter) {
            self.parent = parent
        }

        deinit {
            presentationTask?.cancel()
            presentedMenu?.cancelTracking()
        }

        func present() {
            guard presentedMenu == nil,
                  presentationTask == nil else {
                return
            }

            presentationTask = Task { @MainActor [weak self] in
                guard let self,
                      !Task.isCancelled else {
                    return
                }

                presentationTask = nil
                showMenu()
            }
        }

        func dismiss() {
            presentationTask?.cancel()
            presentationTask = nil
            presentedMenu?.cancelTracking()
            presentedMenu = nil
            items = []
        }

        func menuDidClose(_ menu: NSMenu) {
            guard menu === presentedMenu else {
                return
            }

            presentedMenu = nil
            items = []

            if parent.isPresented {
                parent.isPresented = false
            }
        }

        private func showMenu() {
            guard presentedMenu == nil,
                  parent.isPresented,
                  let anchorView else {
                return
            }

            items = parent.items

            let menu = NSMenu(title: "Actions")
            menu.delegate = self
            for item in items {
                if item.startsGroup && !menu.items.isEmpty {
                    menu.addItem(NSMenuItem.separator())
                }
                menu.addItem(menuItem(for: item))
            }

            presentedMenu = menu
            let point = popUpPoint(for: menu, relativeTo: anchorView)
            menu.popUp(positioning: nil, at: point, in: anchorView)
        }

        @objc private func performMenuItem(_ sender: NSMenuItem) {
            guard let actionBox = sender.representedObject as? StatusPanelMenuItemActionBox,
                  actionBox.isEnabled else {
                return
            }

            actionBox.action()
        }

        private func menuItem(for item: StatusPanelActionItem) -> NSMenuItem {
            let menuItem = NSMenuItem(
                title: item.title,
                action: #selector(performMenuItem(_:)),
                keyEquivalent: ""
            )
            menuItem.target = self
            menuItem.representedObject = StatusPanelMenuItemActionBox(
                id: item.id,
                isEnabled: item.isEnabled,
                action: item.action
            )
            menuItem.isEnabled = item.isEnabled
            menuItem.image = Self.systemMenuImage(
                named: item.systemImage,
                title: item.title,
                role: item.role,
                isEnabled: item.isEnabled
            )
            Self.applyRoleStyle(to: menuItem, role: item.role, isEnabled: item.isEnabled)
            return menuItem
        }

        private func popUpPoint(for menu: NSMenu, relativeTo anchorView: NSView) -> NSPoint {
            switch parent.placement {
            case .above:
                return anchorBottomRightAlignedPopUpPoint(for: menu, relativeTo: anchorView)
            case .below:
                return NSPoint(x: anchorView.bounds.minX, y: anchorView.bounds.minY - 2)
            case .panelFooterTopTrailing:
                return panelFooterTopTrailingPopUpPoint(for: menu, relativeTo: anchorView)
            }
        }

        private func anchorBottomRightAlignedPopUpPoint(
            for menu: NSMenu,
            relativeTo anchorView: NSView
        ) -> NSPoint {
            guard let parentWindow = anchorView.window else {
                return NSPoint(x: anchorView.bounds.minX, y: anchorView.bounds.maxY)
            }

            let menuSize = menu.size
            let anchorScreenRect = parentWindow.convertToScreen(anchorView.convert(anchorView.bounds, to: nil))
            let screenFrame = (parentWindow.screen ?? NSScreen.main)?.visibleFrame ?? parentWindow.frame
            let x = Self.clamp(
                anchorScreenRect.maxX - menuSize.width,
                lower: screenFrame.minX + Self.screenInset,
                upper: screenFrame.maxX - menuSize.width - Self.screenInset
            )
            let y = Self.clamp(
                anchorScreenRect.minY + menuSize.height,
                lower: screenFrame.minY + menuSize.height + Self.screenInset,
                upper: screenFrame.maxY - Self.screenInset
            )
            let screenPoint = NSPoint(x: x, y: y)
            let windowPoint = parentWindow.convertFromScreen(NSRect(origin: screenPoint, size: .zero)).origin
            return anchorView.convert(windowPoint, from: nil)
        }

        private func panelFooterTopTrailingPopUpPoint(
            for menu: NSMenu,
            relativeTo anchorView: NSView
        ) -> NSPoint {
            guard let parentWindow = anchorView.window,
                  let contentView = parentWindow.contentView else {
                return anchorBottomRightAlignedPopUpPoint(for: menu, relativeTo: anchorView)
            }

            let menuSize = menu.size
            let panelScreenRect = parentWindow.convertToScreen(contentView.convert(contentView.bounds, to: nil))
            let screenFrame = (parentWindow.screen ?? NSScreen.main)?.visibleFrame ?? parentWindow.frame
            let x = Self.clamp(
                panelScreenRect.maxX - menuSize.width - Self.panelInset,
                lower: screenFrame.minX + Self.screenInset,
                upper: screenFrame.maxX - menuSize.width - Self.screenInset
            )
            let y = Self.clamp(
                panelScreenRect.minY
                    + Self.panelInset
                    + Self.footerActionGroupHeight
                    + Self.menuFooterGap
                    + menuSize.height,
                lower: screenFrame.minY + menuSize.height + Self.screenInset,
                upper: screenFrame.maxY - Self.screenInset
            )
            let screenPoint = NSPoint(x: x, y: y)
            let windowPoint = parentWindow.convertFromScreen(NSRect(origin: screenPoint, size: .zero)).origin
            return anchorView.convert(windowPoint, from: nil)
        }

        private static let screenInset: CGFloat = 8
        private static let panelInset: CGFloat = 12
        private static let footerActionGroupHeight: CGFloat = 36
        private static let menuFooterGap: CGFloat = 4

        private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
            let resolvedUpper = max(lower, upper)
            return min(max(value, lower), resolvedUpper)
        }

        private static func systemMenuImage(
            named systemName: String,
            title: String,
            role: StatusPanelActionRole,
            isEnabled: Bool
        ) -> NSImage? {
            let tintColor = destructiveTintColor(for: role, isEnabled: isEnabled)
            guard let image = NSImage(systemSymbolName: systemName, accessibilityDescription: title)?
                .withSymbolConfiguration(.init(pointSize: 16, weight: .regular)) else {
                return nil
            }

            let size = NSSize(width: 16, height: 16)
            let menuImage = NSImage(size: size, flipped: false) { rect in
                let drawRect = fittedRect(for: image.size, in: rect)
                image.draw(
                    in: drawRect,
                    from: NSRect(origin: .zero, size: image.size),
                    operation: .sourceOver,
                    fraction: 1
                )
                (tintColor ?? .black).setFill()
                drawRect.fill(using: .sourceAtop)
                return true
            }
            menuImage.isTemplate = tintColor == nil
            return menuImage
        }

        private static func fittedRect(for imageSize: NSSize, in rect: NSRect) -> NSRect {
            guard imageSize.width > 0, imageSize.height > 0 else {
                return rect
            }

            let scale = min(rect.width / imageSize.width, rect.height / imageSize.height)
            let size = NSSize(width: imageSize.width * scale, height: imageSize.height * scale)
            return NSRect(
                x: rect.midX - size.width / 2,
                y: rect.midY - size.height / 2,
                width: size.width,
                height: size.height
            )
        }

        private static func applyRoleStyle(
            to menuItem: NSMenuItem,
            role: StatusPanelActionRole,
            isEnabled: Bool
        ) {
            guard let tintColor = destructiveTintColor(for: role, isEnabled: isEnabled) else {
                return
            }

            menuItem.attributedTitle = NSAttributedString(
                string: menuItem.title,
                attributes: [
                    .font: NSFont.menuFont(ofSize: 0),
                    .foregroundColor: tintColor
                ]
            )
        }

        private static func destructiveTintColor(
            for role: StatusPanelActionRole,
            isEnabled: Bool
        ) -> NSColor? {
            guard isEnabled else {
                return nil
            }

            switch role {
            case .normal:
                return nil
            case .destructive:
                return .systemRed
            }
        }
    }
}

@MainActor
private final class StatusPanelMenuItemActionBox {
    let id: String
    let isEnabled: Bool
    let action: @MainActor () -> Void

    init(id: String, isEnabled: Bool, action: @escaping @MainActor () -> Void) {
        self.id = id
        self.isEnabled = isEnabled
        self.action = action
    }
}

private final class StatusPanelActionMenuAnchorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
