import AppKit
import Combine

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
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
        self.appCoordinator = appCoordinator
        self.panelController = panelController
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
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

        appCoordinator.usageStore.$summary
            .sink { _ in update() }
            .store(in: &cancellables)

        appCoordinator.usageStore.$lastRefreshDate
            .sink { _ in update() }
            .store(in: &cancellables)

        appCoordinator.quotaStore.$snapshot
            .sink { _ in update() }
            .store(in: &cancellables)

        appCoordinator.$isRefreshingQuota
            .sink { _ in update() }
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
            latestRefreshDate: [
                appCoordinator.quotaStore.snapshot.lastRefreshDate,
                appCoordinator.usageStore.lastRefreshDate
            ].compactMap(\.self).max()
        )
        let render = appCoordinator.menuBarDisplayStore.render(snapshot: snapshot)

        if shouldUseNativeStatusButton(for: render) {
            let title = render.widgets.contains(.text) ? render.title : ""
            button.image = render.showsIcon ? makeStatusImage() : nil
            button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
            button.title = title
            statusItem.length = title.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
        } else {
            let image = makeStatusWidgetImage(render: render, snapshot: snapshot)
            button.image = image
            button.imagePosition = .imageOnly
            button.title = ""
            statusItem.length = max(NSStatusItem.squareLength, image.size.width + 8)
        }

        button.toolTip = render.tooltip
        button.setAccessibilityLabel(render.title.isEmpty ? "CodexMeter" : "CodexMeter \(render.title)")
    }

    private func shouldUseNativeStatusButton(for render: MenuBarDisplayRender) -> Bool {
        render.widgets.allSatisfy { widget in
            widget == .icon || widget == .text
        }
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

    private func makeStatusWidgetImage(render: MenuBarDisplayRender, snapshot: MenuBarDisplaySnapshot) -> NSImage {
        let widgets = render.widgets.isEmpty ? [.text] : render.widgets
        let height: CGFloat = 18
        let spacing: CGFloat = 5
        let widths = widgets.map { widgetWidth($0, text: render.title) }
        let width = max(
            height,
            widths.reduce(0, +) + spacing * CGFloat(max(0, widgets.count - 1))
        )

        let image = NSImage(size: NSSize(width: ceil(width), height: height))
        image.lockFocus()

        var x: CGFloat = 0
        for (index, widget) in widgets.enumerated() {
            let widgetWidth = widths[index]
            let rect = NSRect(x: x, y: 0, width: widgetWidth, height: height)
            drawWidget(widget, in: rect, render: render, snapshot: snapshot)
            x += widgetWidth + spacing
        }

        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private func widgetWidth(_ widget: MenuBarDisplayWidgetType, text: String) -> CGFloat {
        switch widget {
        case .icon, .state:
            return 18
        case .text:
            let displayText = text.isEmpty ? "--" : text
            return ceil(displayText.size(withAttributes: [.font: widgetTextFont]).width)
        case .mini:
            return 38
        case .barChart:
            return 28
        case .lineChart:
            return 36
        case .pieChart:
            return 18
        case .stack:
            return 42
        }
    }

    private var widgetTextFont: NSFont {
        NSFont.systemFont(ofSize: 12, weight: .semibold)
    }

    private var widgetSmallFont: NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: 7.4, weight: .semibold)
    }

    private func drawWidget(
        _ widget: MenuBarDisplayWidgetType,
        in rect: NSRect,
        render: MenuBarDisplayRender,
        snapshot: MenuBarDisplaySnapshot
    ) {
        switch widget {
        case .icon:
            drawIcon(in: rect)
        case .text:
            drawText(render.title.isEmpty ? "--" : render.title, in: rect)
        case .mini:
            drawMini(in: rect, snapshot: snapshot)
        case .barChart:
            drawBarChart(in: rect, snapshot: snapshot)
        case .lineChart:
            drawLineChart(in: rect, snapshot: snapshot)
        case .pieChart:
            drawPieChart(in: rect, snapshot: snapshot)
        case .stack:
            drawStack(in: rect, snapshot: snapshot)
        case .state:
            drawState(in: rect, snapshot: snapshot)
        }
    }

    private func drawIcon(in rect: NSRect) {
        let image = makeStatusImage()
        image.draw(in: rect.insetBy(dx: 1, dy: 1))
    }

    private func drawText(_ text: String, in rect: NSRect) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: widgetTextFont,
            .foregroundColor: NSColor.labelColor
        ]
        let size = text.size(withAttributes: attributes)
        let origin = NSPoint(
            x: rect.minX,
            y: rect.midY - size.height / 2
        )
        text.draw(at: origin, withAttributes: attributes)
    }

    private func drawMini(in rect: NSRect, snapshot: MenuBarDisplaySnapshot) {
        drawSmallText("5H \(quotaValue(snapshot.quota.fiveHourMeter))", at: NSPoint(x: rect.minX, y: rect.midY - 0.5))
        drawSmallText("W \(quotaValue(snapshot.quota.weeklyMeter))", at: NSPoint(x: rect.minX, y: rect.minY - 1))
    }

    private func drawStack(in rect: NSRect, snapshot: MenuBarDisplaySnapshot) {
        drawSmallText("5H \(quotaValue(snapshot.quota.fiveHourMeter))", at: NSPoint(x: rect.minX, y: rect.midY - 0.5))
        drawSmallText("W \(quotaValue(snapshot.quota.weeklyMeter))", at: NSPoint(x: rect.minX, y: rect.minY - 1))
    }

    private func drawSmallText(_ text: String, at point: NSPoint) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: widgetSmallFont,
            .foregroundColor: NSColor.labelColor
        ]
        text.draw(at: point, withAttributes: attributes)
    }

    private func drawBarChart(in rect: NSRect, snapshot: MenuBarDisplaySnapshot) {
        let percents = [
            quotaPercent(snapshot.quota.fiveHourMeter),
            quotaPercent(snapshot.quota.weeklyMeter),
            quotaPercent(snapshot.quota.fiveHourMeter) * 0.72,
            quotaPercent(snapshot.quota.weeklyMeter) * 0.84
        ]
        let barWidth: CGFloat = 4
        let gap: CGFloat = 3
        let maxHeight = rect.height - 2
        for (index, percent) in percents.enumerated() {
            let height = max(3, maxHeight * percent)
            let x = rect.minX + CGFloat(index) * (barWidth + gap)
            let y = rect.minY + 1
            let path = NSBezierPath(roundedRect: NSRect(x: x, y: y, width: barWidth, height: height), xRadius: 1.5, yRadius: 1.5)
            (index == 0 ? NSColor.controlAccentColor : NSColor.secondaryLabelColor).setFill()
            path.fill()
        }
    }

    private func drawLineChart(in rect: NSRect, snapshot: MenuBarDisplaySnapshot) {
        let first = quotaPercent(snapshot.quota.fiveHourMeter)
        let second = quotaPercent(snapshot.quota.weeklyMeter)
        let values = [
            max(0.12, first * 0.8),
            0.32,
            max(0.15, second * 0.72),
            0.58,
            max(0.18, first),
            max(0.15, second)
        ]
        let path = NSBezierPath()
        for (index, value) in values.enumerated() {
            let point = NSPoint(
                x: rect.minX + rect.width * CGFloat(index) / CGFloat(values.count - 1),
                y: rect.minY + rect.height * value
            )
            if index == 0 {
                path.move(to: point)
            } else {
                path.line(to: point)
            }
        }
        path.lineWidth = 1.4
        NSColor.labelColor.withAlphaComponent(0.85).setStroke()
        path.stroke()
    }

    private func drawPieChart(in rect: NSRect, snapshot: MenuBarDisplaySnapshot) {
        let bounds = rect.insetBy(dx: 2, dy: 2)
        let background = NSBezierPath(ovalIn: bounds)
        NSColor.secondaryLabelColor.withAlphaComponent(0.25).setStroke()
        background.lineWidth = 2
        background.stroke()

        drawArc(in: bounds, percent: quotaPercent(snapshot.quota.fiveHourMeter), color: .controlAccentColor, lineWidth: 2.4, startAngle: 90)
        drawArc(in: bounds.insetBy(dx: 4, dy: 4), percent: quotaPercent(snapshot.quota.weeklyMeter), color: .secondaryLabelColor, lineWidth: 1.6, startAngle: -90)
    }

    private func drawArc(in rect: NSRect, percent: CGFloat, color: NSColor, lineWidth: CGFloat, startAngle: CGFloat) {
        let path = NSBezierPath()
        let endAngle = startAngle - max(0.05, percent) * 360
        path.appendArc(
            withCenter: NSPoint(x: rect.midX, y: rect.midY),
            radius: min(rect.width, rect.height) / 2,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: true
        )
        path.lineWidth = lineWidth
        color.setStroke()
        path.stroke()
    }

    private func drawState(in rect: NSRect, snapshot: MenuBarDisplaySnapshot) {
        let color = stateColor(snapshot: snapshot)
        color.setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 4, dy: 4)).fill()
    }

    private func quotaValue(_ meter: CodexQuotaMeterSnapshot) -> String {
        meter.remainingPercent.map { "\($0)" } ?? "--"
    }

    private func quotaPercent(_ meter: CodexQuotaMeterSnapshot) -> CGFloat {
        guard let percent = meter.remainingPercent else {
            return 0.5
        }
        return CGFloat(max(0, min(100, percent))) / 100
    }

    private func stateColor(snapshot: MenuBarDisplaySnapshot) -> NSColor {
        if snapshot.isRefreshingQuota {
            return .systemBlue
        }

        let remaining = min(
            snapshot.quota.fiveHourMeter.remainingPercent ?? 100,
            snapshot.quota.weeklyMeter.remainingPercent ?? 100
        )

        if remaining <= 15 {
            return .systemRed
        }
        if remaining <= 35 {
            return .systemOrange
        }
        return .systemGreen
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
