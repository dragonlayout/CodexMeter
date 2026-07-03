import Combine
import SwiftUI
import UniformTypeIdentifiers

enum SettingsPage: String, CaseIterable, Identifiable {
    case general = "General"
    case menuBar = "Menu Bar"
    case accounts = "Accounts"
    case usage = "Usage"
    case privacy = "Privacy"
    case storage = "Storage"

    var id: String {
        rawValue
    }

    var symbolName: String {
        switch self {
        case .general:
            return "gearshape"
        case .menuBar:
            return "menubar.rectangle"
        case .accounts:
            return "person.2"
        case .usage:
            return "chart.bar"
        case .privacy:
            return "lock.shield"
        case .storage:
            return "internaldrive"
        }
    }
}

@MainActor
final class SettingsViewState: ObservableObject {
    @Published var selectedPage: SettingsPage = .general
}

struct SettingsSidebarPane: View {
    @ObservedObject private var viewState: SettingsViewState

    private let sidebarWidth: CGFloat = 200

    init(viewState: SettingsViewState) {
        self.viewState = viewState
    }

    private var selectedPage: Binding<SettingsPage?> {
        Binding {
            viewState.selectedPage
        } set: { selectedPage in
            viewState.selectedPage = selectedPage ?? .general
        }
    }

    var body: some View {
        List(selection: selectedPage) {
            ForEach(SettingsPage.allCases) { page in
                Label(page.rawValue, systemImage: page.symbolName)
                    .tag(page)
            }
        }
        .listStyle(.sidebar)
        .scrollDisabled(true)
        .toolbar(removing: .sidebarToggle)
        .navigationSplitViewColumnWidth(sidebarWidth)
    }
}

struct SettingsDetailPane: View {
    private let appCoordinator: AppCoordinator

    @ObservedObject private var viewState: SettingsViewState

    init(appCoordinator: AppCoordinator, viewState: SettingsViewState) {
        self.appCoordinator = appCoordinator
        self.viewState = viewState
    }

    private var currentPage: SettingsPage {
        viewState.selectedPage
    }

    var body: some View {
        detailView
            .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private var detailView: some View {
        switch currentPage {
        case .general:
            GeneralSettingsView(appCoordinator: appCoordinator)
        case .menuBar:
            MenuBarSettingsView(appCoordinator: appCoordinator)
        case .accounts:
            AccountsSettingsView(appCoordinator: appCoordinator)
        case .usage:
            UsageSettingsView(appCoordinator: appCoordinator)
        case .privacy:
            PrivacySettingsView(appCoordinator: appCoordinator)
        case .storage:
            StorageSettingsView(appCoordinator: appCoordinator)
        }
    }
}

private struct GeneralSettingsView: View {
    @ObservedObject private var launchAtLoginController: LaunchAtLoginController
    @ObservedObject private var authWriter: CodexAuthWriter
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _launchAtLoginController = ObservedObject(wrappedValue: appCoordinator.launchAtLoginController)
        _authWriter = ObservedObject(wrappedValue: appCoordinator.authWriter)
    }

    var body: some View {
        Form {
            Section("Application") {
                Toggle(
                    "Launch at login",
                    isOn: Binding(
                        get: { launchAtLoginController.isEnabled },
                        set: { launchAtLoginController.setEnabled($0) }
                    )
                )

                if let error = launchAtLoginController.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Section("Codex Runtime") {
                SettingsValueRow(title: "auth.json", value: authWriter.authFileExists ? "Found" : "Missing")
                SettingsValueRow(title: "Running Codex apps", value: "\(authWriter.runningCodexAppCount)")

                Button {
                    appCoordinator.refreshQuotaState()
                } label: {
                    Label(appCoordinator.isRefreshingQuota ? "Refreshing" : "Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(appCoordinator.isRefreshingQuota)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                appCoordinator.refreshLocalState()
            }
        }
    }
}

private struct MenuBarSettingsView: View {
    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var usageStore: CodexUsageStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var displayStore: MenuBarDisplayStore

    init(appCoordinator: AppCoordinator) {
        _appCoordinator = ObservedObject(wrappedValue: appCoordinator)
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _usageStore = ObservedObject(wrappedValue: appCoordinator.usageStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
        _displayStore = ObservedObject(wrappedValue: appCoordinator.menuBarDisplayStore)
    }

    var body: some View {
        Form {
            Section {
                MenuBarComponentSelector(
                    activeComponents: displayStore.configuration.widgets.compactMap {
                        MenuBarDisplayComponentCatalog.definition(for: $0)
                    },
                    inactiveComponents: MenuBarDisplayComponentCatalog.all.filter {
                        !displayStore.configuration.widgets.contains($0.type)
                    },
                    onToggle: { component in
                        let isEnabled = displayStore.configuration.widgets.contains(component.type)
                        displayStore.setWidget(component.type, enabled: !isEnabled)
                    },
                    onMove: { component, target in
                        displayStore.moveWidget(component.type, before: target?.type)
                    }
                )
            }

            Section("Preview") {
                MenuBarDisplayPreview(render: render, previewData: previewData)
            }

            Section("Format") {
                Toggle(
                    "Show descriptive labels",
                    isOn: Binding(
                        get: { displayStore.configuration.showDescriptiveLabels },
                        set: { displayStore.setShowDescriptiveLabels($0) }
                    )
                )

                Picker("Separator", selection: separatorBinding) {
                    ForEach(MenuBarDisplaySeparator.allCases) { separator in
                        Text(separator.title).tag(separator)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
    }

    private var separatorBinding: Binding<MenuBarDisplaySeparator> {
        Binding {
            displayStore.configuration.separator
        } set: { separator in
            displayStore.setSeparator(separator)
        }
    }

    private var render: MenuBarDisplayRender {
        displayStore.render(snapshot: snapshot)
    }

    private var snapshot: MenuBarDisplaySnapshot {
        MenuBarDisplaySnapshot(
            activeAccount: accountStore.activeAccount,
            quota: quotaStore.snapshot,
            usage: usageStore.summary,
            isRefreshingQuota: appCoordinator.isRefreshingQuota,
            latestRefreshDate: [
                quotaStore.snapshot.lastRefreshDate,
                usageStore.lastRefreshDate
            ].compactMap(\.self).max()
        )
    }

    private var previewData: MenuBarWidgetPreviewData {
        MenuBarWidgetPreviewData(snapshot: snapshot, text: render.title)
    }
}

private struct MenuBarDisplayPreview: View {
    let render: MenuBarDisplayRender
    let previewData: MenuBarWidgetPreviewData

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(render.widgets) { widget in
                    MenuBarWidgetPreviewContent(
                        widget: widget,
                        data: previewData,
                        isActive: true
                    )
                    .fixedSize()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

private struct MenuBarWidgetPreviewData: Equatable {
    var text: String
    var fiveHourText: String
    var weeklyText: String
    var fiveHourPercent: Int?
    var weeklyPercent: Int?
    var isRefreshing: Bool

    static let sample = MenuBarWidgetPreviewData(
        text: "5H 10% · W 68%",
        fiveHourText: "10%",
        weeklyText: "68%",
        fiveHourPercent: 10,
        weeklyPercent: 68,
        isRefreshing: false
    )

    init(
        text: String,
        fiveHourText: String,
        weeklyText: String,
        fiveHourPercent: Int?,
        weeklyPercent: Int?,
        isRefreshing: Bool
    ) {
        self.text = text
        self.fiveHourText = fiveHourText
        self.weeklyText = weeklyText
        self.fiveHourPercent = fiveHourPercent
        self.weeklyPercent = weeklyPercent
        self.isRefreshing = isRefreshing
    }

    init(snapshot: MenuBarDisplaySnapshot, text: String) {
        self.text = text.isEmpty ? "--" : text
        fiveHourText = snapshot.quota.fiveHourMeter.remainingPercent.map { "\($0)%" } ?? "--"
        weeklyText = snapshot.quota.weeklyMeter.remainingPercent.map { "\($0)%" } ?? "--"
        fiveHourPercent = snapshot.quota.fiveHourMeter.remainingPercent
        weeklyPercent = snapshot.quota.weeklyMeter.remainingPercent
        isRefreshing = snapshot.isRefreshingQuota
    }
}

private struct MenuBarWidgetPreviewContent: View {
    let widget: MenuBarDisplayWidgetType
    let data: MenuBarWidgetPreviewData
    let isActive: Bool

    var body: some View {
        Group {
            switch widget {
            case .icon:
                Image(systemName: "chart.bar.xaxis")
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 22, height: 18)
            case .text:
                Text(data.text)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
            case .mini:
                VStack(alignment: .leading, spacing: 1) {
                    miniRow(label: "5H", value: data.fiveHourText)
                    miniRow(label: "W", value: data.weeklyText)
                }
                .frame(width: 43, height: 20, alignment: .leading)
            case .barChart:
                MenuBarBarChartPreview(
                    fiveHourPercent: data.fiveHourPercent,
                    weeklyPercent: data.weeklyPercent
                )
                .frame(width: 34, height: 20)
            case .lineChart:
                MenuBarLineChartPreview(
                    fiveHourPercent: data.fiveHourPercent,
                    weeklyPercent: data.weeklyPercent
                )
                .frame(width: 42, height: 20)
            case .pieChart:
                MenuBarPieChartPreview(
                    fiveHourPercent: data.fiveHourPercent,
                    weeklyPercent: data.weeklyPercent
                )
                .frame(width: 22, height: 20)
            case .stack:
                VStack(alignment: .leading, spacing: 1) {
                    Text("5H \(data.fiveHourText)")
                    Text("W \(data.weeklyText)")
                }
                .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(width: 48, height: 20, alignment: .leading)
            case .state:
                Circle()
                    .fill(stateColor)
                    .frame(width: 10, height: 10)
                    .frame(width: 22, height: 18)
            }
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, 6)
        .frame(minWidth: minimumWidth, minHeight: 32)
        .background(backgroundColor, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isActive ? 1 : 0.5)
        }
    }

    private func miniRow(label: String, value: String) -> some View {
        HStack(spacing: 3) {
            Text(label)
                .foregroundStyle(.secondary)
            Text(value)
        }
        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
        .monospacedDigit()
    }

    private var horizontalPadding: CGFloat {
        switch widget {
        case .text:
            return 9
        default:
            return 8
        }
    }

    private var minimumWidth: CGFloat {
        switch widget {
        case .text:
            return 74
        case .icon, .state, .pieChart:
            return 38
        case .mini, .barChart, .lineChart, .stack:
            return 50
        }
    }

    private var backgroundColor: Color {
        Color(nsColor: .textBackgroundColor)
    }

    private var borderColor: Color {
        Color(nsColor: .separatorColor).opacity(isActive ? 0.75 : 0.45)
    }

    private var foregroundColor: Color {
        isActive ? Color.primary : Color(nsColor: .secondaryLabelColor)
    }

    private var stateColor: Color {
        guard !data.isRefreshing else {
            return .blue
        }

        let remaining = min(data.fiveHourPercent ?? 100, data.weeklyPercent ?? 100)
        if remaining <= 15 {
            return .red
        }
        if remaining <= 35 {
            return .orange
        }
        return .green
    }
}

private struct MenuBarBarChartPreview: View {
    let fiveHourPercent: Int?
    let weeklyPercent: Int?

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            bar(percent: fiveHourPercent, color: .accentColor)
            bar(percent: weeklyPercent, color: .secondary)
            Spacer()
        }
    }

    private func bar(percent: Int?, color: Color) -> some View {
        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(color.opacity(percent == nil ? 0.35 : 0.95))
            .frame(width: 5, height: max(3, CGFloat(percent ?? 50) / 100 * 18))
    }
}

private struct MenuBarLineChartPreview: View {
    let fiveHourPercent: Int?
    let weeklyPercent: Int?

    private var values: [CGFloat] {
        let first = CGFloat(fiveHourPercent ?? 50) / 100
        let second = CGFloat(weeklyPercent ?? 50) / 100
        return [
            max(0.12, first * 0.8),
            0.32,
            max(0.15, second * 0.72),
            0.58,
            max(0.18, first),
            max(0.15, second)
        ]
    }

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let points = values.enumerated().map { index, value in
                    CGPoint(
                        x: proxy.size.width * CGFloat(index) / CGFloat(values.count - 1),
                        y: proxy.size.height * (1 - value)
                    )
                }

                guard let first = points.first else {
                    return
                }

                path.move(to: first)
                points.dropFirst().forEach { point in
                    path.addLine(to: point)
                }
            }
            .stroke(Color.primary.opacity(0.82), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct MenuBarPieChartPreview: View {
    let fiveHourPercent: Int?
    let weeklyPercent: Int?

    private var fiveHourValue: Double {
        Double(fiveHourPercent ?? 50) / 100
    }

    private var weeklyValue: Double {
        Double(weeklyPercent ?? 50) / 100
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.25), lineWidth: 3)
            Circle()
                .trim(from: 0, to: fiveHourValue)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: 0, to: weeklyValue)
                .stroke(Color.secondary.opacity(0.8), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(90))
                .padding(4)
        }
    }
}

private struct MenuBarComponentSelector: View {
    let activeComponents: [MenuBarDisplayComponentDefinition]
    let inactiveComponents: [MenuBarDisplayComponentDefinition]
    let onToggle: (MenuBarDisplayComponentDefinition) -> Void
    let onMove: (MenuBarDisplayComponentDefinition, MenuBarDisplayComponentDefinition?) -> Void

    @State private var draggingWidget: MenuBarDisplayWidgetType?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(activeComponents) { component in
                    MenuBarComponentPreviewButton(
                        component: component,
                        isActive: true,
                        draggingWidget: $draggingWidget,
                        onToggle: {
                            onToggle(component)
                        },
                        onMove: { draggedWidget, targetWidget in
                            guard let draggedComponent = MenuBarDisplayComponentCatalog.definition(for: draggedWidget) else {
                                return
                            }
                            onMove(draggedComponent, targetWidget.flatMap(MenuBarDisplayComponentCatalog.definition))
                        }
                    )
                    .padding(.vertical, 7)
                }

                MenuBarComponentDropTarget(
                    draggingWidget: $draggingWidget,
                    onDrop: { widget in
                        guard let component = MenuBarDisplayComponentCatalog.definition(for: widget) else {
                            return
                        }
                        onMove(component, nil)
                    }
                )

                Divider()
                    .frame(height: 34)
                    .padding(.horizontal, 8)

                ForEach(inactiveComponents) { component in
                    MenuBarComponentPreviewButton(
                        component: component,
                        isActive: false,
                        draggingWidget: $draggingWidget,
                        onToggle: {
                            onToggle(component)
                        },
                        onMove: { _, _ in }
                    )
                    .padding(.vertical, 7)
                }
            }
            .padding(.horizontal, 9)
        }
        .frame(height: 58)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct MenuBarComponentPreviewButton: View {
    let component: MenuBarDisplayComponentDefinition
    let isActive: Bool
    @Binding var draggingWidget: MenuBarDisplayWidgetType?
    let onToggle: () -> Void
    let onMove: (MenuBarDisplayWidgetType, MenuBarDisplayWidgetType?) -> Void

    @ViewBuilder
    var body: some View {
        if isActive {
            token
                .onDrag {
                    draggingWidget = component.type
                    return NSItemProvider(object: component.type.rawValue as NSString)
                }
                .onDrop(of: [UTType.text], isTargeted: nil) { _ in
                    guard let draggingWidget, draggingWidget != component.type else {
                        return false
                    }

                    onMove(draggingWidget, component.type)
                    self.draggingWidget = nil
                    return true
                }
        } else {
            token
        }
    }

    private var token: some View {
        Button {
            onToggle()
        } label: {
            MenuBarWidgetPreviewContent(
                widget: component.type,
                data: .sample,
                isActive: isActive
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isActive ? "Hide \(component.title)" : "Show \(component.title)")
        .accessibilityLabel("\(component.title), \(isActive ? "visible" : "hidden")")
    }
}

private struct MenuBarComponentDropTarget: View {
    @Binding var draggingWidget: MenuBarDisplayWidgetType?
    let onDrop: (MenuBarDisplayWidgetType) -> Void

    var body: some View {
        Color.clear
            .frame(width: 14, height: 42)
            .onDrop(of: [UTType.text], isTargeted: nil) { _ in
                guard let draggingWidget else {
                    return false
                }

                onDrop(draggingWidget)
                self.draggingWidget = nil
                return true
            }
    }
}

private struct AccountsSettingsView: View {
    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
    }

    var body: some View {
        Form {
            Section("Actions") {
                HStack {
                    Button {
                        appCoordinator.addAccountWithOAuth()
                    } label: {
                        Label(appCoordinator.isLoggingIn ? "Signing in" : "Add Account", systemImage: "plus")
                    }
                    .disabled(appCoordinator.isLoggingIn)

                    Button {
                        appCoordinator.importCurrentCodexAuth()
                    } label: {
                        Label("Import auth.json", systemImage: "square.and.arrow.down")
                    }

                    Button {
                        appCoordinator.revealAccountsFile()
                    } label: {
                        Label("Reveal accounts.json", systemImage: "doc")
                    }

                    Button {
                        appCoordinator.refreshActiveToken()
                    } label: {
                        Label(appCoordinator.isRefreshingToken ? "Refreshing" : "Refresh Token", systemImage: "key.viewfinder")
                    }
                    .disabled(accountStore.activeAccount?.kind != .chatgptOAuth || appCoordinator.isRefreshingToken)
                }

                if let error = appCoordinator.lastError {
                    Label(error, systemImage: "xmark.octagon")
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if let message = appCoordinator.lastMessage {
                    Label(message, systemImage: "checkmark.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Saved Accounts") {
                if accountStore.accounts.isEmpty {
                    Text("No accounts saved.")
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 8) {
                        ForEach(accountStore.accounts) { account in
                            AccountSettingsRow(
                                account: account,
                                isActive: account.id == accountStore.document.activeAccountId,
                                onUse: {
                                    appCoordinator.switchToAccount(account)
                                },
                                onRemove: {
                                    appCoordinator.removeAccount(account)
                                }
                            )
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct UsageSettingsView: View {
    @ObservedObject private var usageStore: CodexUsageStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _usageStore = ObservedObject(wrappedValue: appCoordinator.usageStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
    }

    var body: some View {
        Form {
            Section("Quota") {
                SettingsValueRow(title: "5H", value: quotaStore.snapshot.fiveHourWindow)
                SettingsValueRow(title: "Weekly", value: quotaStore.snapshot.weeklyWindow)
                SettingsValueRow(title: "Reset", value: quotaStore.snapshot.resetHint)
            }

            Section("Local Sessions") {
                SettingsValueRow(title: "Current sessions", value: "\(usageStore.summary.sessionFileCount)")
                SettingsValueRow(title: "Archived sessions", value: "\(usageStore.summary.archivedSessionFileCount)")
                SettingsValueRow(title: "Storage", value: usageStore.summary.formattedSize)

                Button {
                    appCoordinator.refreshQuotaState()
                } label: {
                    Label(appCoordinator.isRefreshingQuota ? "Refreshing" : "Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(appCoordinator.isRefreshingQuota)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PrivacySettingsView: View {
    @ObservedObject private var accountStore: CodexAccountStore
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
    }

    var body: some View {
        Form {
            Section("Local Data") {
                SettingsValueRow(title: "Account storage", value: accountStore.accountsFileURL.path)
                SettingsValueRow(title: "Codex auth", value: appCoordinator.authWriter.authFileURL.path)
                Text("Tokens are stored locally in JSON files with owner-only permissions.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Switching") {
                Text("Switching writes the selected auth snapshot to ~/.codex/auth.json. Running Codex clients should be restarted after a switch.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct StorageSettingsView: View {
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var authWriter: CodexAuthWriter
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _authWriter = ObservedObject(wrappedValue: appCoordinator.authWriter)
    }

    var body: some View {
        Form {
            Section("Files") {
                PathActionRow(title: "accounts.json", path: accountStore.accountsFileURL.path) {
                    appCoordinator.revealAccountsFile()
                }

                PathActionRow(title: "auth.json", path: authWriter.authFileURL.path) {
                    appCoordinator.revealCodexAuthFile()
                }

                if let backupURL = authWriter.lastBackupURL {
                    PathActionRow(title: "Last backup", path: backupURL.path) {
                        NSWorkspace.shared.activateFileViewerSelecting([backupURL])
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct SettingsValueRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: 140, alignment: .leading)
            Text(value)
                .textSelection(.enabled)
                .lineLimit(2)
            Spacer()
        }
    }
}

private struct PathActionRow: View {
    let title: String
    let path: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }

            Spacer()

            Button {
                action()
            } label: {
                Image(systemName: "arrow.right.doc.on.clipboard")
            }
            .help("Reveal in Finder")
        }
    }
}

private struct AccountSettingsRow: View {
    let account: CodexAccount
    let isActive: Bool
    let onUse: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "person.crop.circle")
                .foregroundStyle(isActive ? .green : .secondary)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(account.displayName)
                    .font(.subheadline.weight(.medium))
                Text(account.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                onUse()
            } label: {
                Label("Use", systemImage: "arrow.right.circle")
            }
            .disabled(isActive)

            Button(role: .destructive) {
                onRemove()
            } label: {
                Image(systemName: "trash")
            }
            .help("Remove")
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

#Preview {
    SettingsDetailPane(appCoordinator: AppCoordinator(), viewState: SettingsViewState())
}
