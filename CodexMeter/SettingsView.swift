import Combine
import SwiftUI

enum SettingsDestination: Hashable, Identifiable {
    case dashboard
    case module(MenuBarDisplayModuleID)
    case application
    case accounts
    case usage
    case privacy
    case storage

    var id: String {
        switch self {
        case .dashboard:
            return "dashboard"
        case let .module(moduleID):
            return "module-\(moduleID.rawValue)"
        case .application:
            return "application"
        case .accounts:
            return "accounts"
        case .usage:
            return "usage"
        case .privacy:
            return "privacy"
        case .storage:
            return "storage"
        }
    }

    var title: String {
        switch self {
        case .dashboard:
            return "Dashboard"
        case let .module(moduleID):
            return moduleID.title
        case .application:
            return "Settings"
        case .accounts:
            return "Accounts"
        case .usage:
            return "Usage"
        case .privacy:
            return "Privacy"
        case .storage:
            return "Storage"
        }
    }

    var symbolName: String {
        switch self {
        case .dashboard:
            return "circle.grid.3x3.fill"
        case let .module(moduleID):
            return moduleID.settingsSymbolName
        case .application:
            return "gearshape"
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

    static let bottomDestinations: [SettingsDestination] = [
        .application,
        .accounts,
        .usage,
        .privacy,
        .storage
    ]
}

@MainActor
final class SettingsViewState: ObservableObject {
    @Published var selectedDestination: SettingsDestination = .dashboard
}

struct SettingsSidebarPane: View {
    @ObservedObject private var viewState: SettingsViewState
    @ObservedObject private var displayStore: MenuBarDisplayStore

    private let sidebarWidth: CGFloat = 180

    init(viewState: SettingsViewState, displayStore: MenuBarDisplayStore) {
        self.viewState = viewState
        _displayStore = ObservedObject(wrappedValue: displayStore)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    SettingsSidebarItem(
                        destination: .dashboard,
                        isSelected: viewState.selectedDestination == .dashboard
                    ) {
                        viewState.selectedDestination = .dashboard
                    }

                    Color.clear
                        .frame(height: 10)

                    ForEach(displayStore.configuration.modules) { module in
                        let destination = SettingsDestination.module(module.id)
                        SettingsSidebarItem(
                            destination: destination,
                            isSelected: viewState.selectedDestination == destination
                        ) {
                            viewState.selectedDestination = destination
                        }
                    }
                }
                .padding(.horizontal, 8)
            }

            HStack(spacing: 0) {
                ForEach(SettingsDestination.bottomDestinations) { destination in
                    SettingsSidebarBottomButton(
                        destination: destination,
                        isSelected: viewState.selectedDestination == destination
                    ) {
                        viewState.selectedDestination = destination
                    }
                }
            }
            .frame(height: 45)
        }
        .toolbar(removing: .sidebarToggle)
        .navigationSplitViewColumnWidth(sidebarWidth)
    }
}

private struct SettingsSidebarItem: View {
    let destination: SettingsDestination
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: destination.symbolName)
                    .font(.system(size: 18, weight: .regular))
                    .frame(width: 18, height: 18)

                Text(destination.title)
                    .font(.system(size: 13, weight: .regular))

                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isSelected ? Color(nsColor: .selectedContentBackgroundColor) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(destination.helpText)
    }
}

private struct SettingsSidebarBottomButton: View {
    let destination: SettingsDestination
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: destination.symbolName)
                .font(.system(size: 18, weight: .regular))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(destination.helpText)
    }
}

private extension SettingsDestination {
    var helpText: String {
        switch self {
        case .dashboard:
            return "Open dashboard"
        case let .module(moduleID):
            return "Open \(moduleID.title) settings"
        case .application:
            return "Open application settings"
        case .accounts:
            return "Open account settings"
        case .usage:
            return "Open usage settings"
        case .privacy:
            return "Open privacy settings"
        case .storage:
            return "Open storage settings"
        }
    }
}

private extension MenuBarDisplayModuleID {
    var settingsSymbolName: String {
        switch self {
        case .fiveHour:
            return "timer"
        case .weekly:
            return "calendar"
        }
    }
}

struct SettingsDetailPane: View {
    private let appCoordinator: AppCoordinator

    @ObservedObject private var viewState: SettingsViewState

    init(appCoordinator: AppCoordinator, viewState: SettingsViewState) {
        self.appCoordinator = appCoordinator
        self.viewState = viewState
    }

    private var currentDestination: SettingsDestination {
        viewState.selectedDestination
    }

    var body: some View {
        detailView
            .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private var detailView: some View {
        switch currentDestination {
        case .dashboard:
            DashboardSettingsView(appCoordinator: appCoordinator)
        case let .module(moduleID):
            ModuleSettingsDetailView(moduleID: moduleID, appCoordinator: appCoordinator)
        case .application:
            ApplicationSettingsView(appCoordinator: appCoordinator)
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

private struct DashboardSettingsView: View {
    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var quotaStore: CodexQuotaStore

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Accounts")
                        .font(.title2.weight(.semibold))

                    Spacer()

                    if let latestRefreshDate {
                        Text("Updated \(latestRefreshDate.formatted(date: .omitted, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        appCoordinator.refreshQuotaState()
                    } label: {
                        SwiftUI.Label(
                            appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas ? "Refreshing" : "Refresh",
                            systemImage: appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas ? "hourglass" : "arrow.clockwise"
                        )
                    }
                    .disabled(appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas)
                }

                if accountStore.accounts.isEmpty {
                    DashboardEmptyCard()
                } else {
                    LazyVGrid(columns: dashboardColumns, alignment: .leading, spacing: 12) {
                        ForEach(accountStore.accounts) { account in
                            let quota = quotaSnapshot(for: account)
                            DashboardAccountCard(
                                account: account,
                                email: CodexAccountDisplay.email(for: account),
                                plan: CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType),
                                quota: quota,
                                subscription: CodexAccountDisplay.subscriptionInfo(for: account),
                                isActive: account.id == accountStore.document.activeAccountId,
                                tokenFailure: appCoordinator.tokenRefreshFailure(for: account.id)
                            )
                        }
                    }
                }

                if let error = appCoordinator.lastError {
                    DashboardStatusMessage(text: error, systemImage: "xmark.octagon", color: .red)
                } else if let message = appCoordinator.lastMessage {
                    DashboardStatusMessage(text: message, systemImage: "checkmark.circle", color: .secondary)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                appCoordinator.refreshLocalState()
            }
        }
    }

    private var dashboardColumns: [GridItem] {
        [
            GridItem(.adaptive(minimum: 300, maximum: 430), spacing: 12, alignment: .top)
        ]
    }

    private var latestRefreshDate: Date? {
        let dates = accountStore.accounts
            .map { quotaSnapshot(for: $0).lastRefreshDate }
            .compactMap(\.self)
        return dates.max()
    }

    private func quotaSnapshot(for account: CodexAccount) -> CodexQuotaSnapshot {
        if account.id == accountStore.document.activeAccountId {
            return quotaStore.snapshot
        }

        return quotaStore.snapshot(for: account)
    }
}

private struct DashboardAccountCard: View {
    let account: CodexAccount
    let email: String
    let plan: CodexPlan
    let quota: CodexQuotaSnapshot
    let subscription: CodexSubscriptionInfo
    let isActive: Bool
    let tokenFailure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            VStack(spacing: 8) {
                DashboardInfoRow(title: "5H", value: quota.fiveHourWindow, systemImage: "timer")
                DashboardInfoRow(title: "Weekly", value: quota.weeklyWindow, systemImage: "calendar")
                DashboardInfoRow(title: "Reset", value: quota.resetHint, systemImage: "arrow.counterclockwise.circle")
            }

            Divider()

            VStack(spacing: 8) {
                DashboardInfoRow(title: "Started", value: DashboardDateText.format(subscription.activeStart), systemImage: "play.circle")
                DashboardInfoRow(title: "Ends", value: DashboardDateText.format(subscription.activeUntil), systemImage: "flag.checkered")
                DashboardInfoRow(title: "Checked", value: DashboardDateText.format(subscription.lastChecked), systemImage: "checkmark.seal")
            }

            if let tokenFailure {
                DashboardStatusMessage(text: tokenFailure, systemImage: "exclamationmark.triangle", color: .orange)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isActive ? Color.accentColor.opacity(0.45) : Color.secondary.opacity(0.12), lineWidth: isActive ? 1.2 : 0.8)
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: account.kind == .chatgptOAuth ? "person.crop.circle" : "key")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                    .frame(width: 22, height: 22)

                VStack(alignment: .leading, spacing: 4) {
                    Text(email)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(account.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)
            }

            HStack(spacing: 6) {
                DashboardPlanBadge(plan: plan)

                if isActive {
                    DashboardPill(text: "Active", color: Color.accentColor)
                }

                if let updated = quota.lastRefreshDate {
                    Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct DashboardInfoRow: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
                .frame(width: 16)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .leading)

            Text(value)
                .font(.callout.weight(.medium))
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 0)
        }
    }
}

private struct DashboardPlanBadge: View {
    let plan: CodexPlan

    var body: some View {
        DashboardPill(text: plan.displayName, color: color)
    }

    private var color: Color {
        switch plan {
        case .free:
            return Color(nsColor: .systemGray)
        case .plus:
            return Color(nsColor: .systemBlue)
        case .pro:
            return Color(nsColor: .systemPurple)
        case .team:
            return Color(nsColor: .systemTeal)
        case .business:
            return Color(nsColor: .systemIndigo)
        case .enterprise:
            return Color(nsColor: .systemRed)
        case .edu:
            return Color(nsColor: .systemGreen)
        case .api:
            return Color(nsColor: .systemCyan)
        case .unknown:
            return Color(nsColor: .tertiaryLabelColor)
        }
    }
}

private struct DashboardPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.13), in: Capsule())
            .overlay(Capsule().stroke(color.opacity(0.25), lineWidth: 0.8))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}

private struct DashboardStatusMessage: View {
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        SwiftUI.Label(text, systemImage: systemImage)
            .font(.caption)
            .foregroundStyle(color)
            .lineLimit(2)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct DashboardEmptyCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SwiftUI.Label("No saved accounts", systemImage: "person.crop.circle.badge.questionmark")
                .font(.headline)
            Text("Add or import a Codex account from Accounts.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private enum DashboardDateText {
    static func format(_ date: Date?) -> String {
        guard let date else {
            return "Not available"
        }

        return date.formatted(date: .abbreviated, time: .shortened)
    }
}

private struct ApplicationSettingsView: View {
    @ObservedObject private var launchAtLoginController: LaunchAtLoginController
    @ObservedObject private var authWriter: CodexAuthWriter
    @ObservedObject private var displayStore: MenuBarDisplayStore
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _launchAtLoginController = ObservedObject(wrappedValue: appCoordinator.launchAtLoginController)
        _authWriter = ObservedObject(wrappedValue: appCoordinator.authWriter)
        _displayStore = ObservedObject(wrappedValue: appCoordinator.menuBarDisplayStore)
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
                    SwiftUI.Label(error, systemImage: "exclamationmark.triangle")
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
                    SwiftUI.Label(appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas ? "Refreshing" : "Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas)
            }

            Section("Menu Bar") {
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
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                appCoordinator.refreshLocalState()
            }
        }
    }

    private var separatorBinding: Binding<MenuBarDisplaySeparator> {
        Binding {
            displayStore.configuration.separator
        } set: { separator in
            displayStore.setSeparator(separator)
        }
    }
}

private struct ModuleSettingsDetailView: View {
    let moduleID: MenuBarDisplayModuleID
    @ObservedObject private var displayStore: MenuBarDisplayStore
    @State private var selectedTab: CodexQuotaModuleSettingsTab = .module

    init(moduleID: MenuBarDisplayModuleID, appCoordinator: AppCoordinator) {
        self.moduleID = moduleID
        _displayStore = ObservedObject(wrappedValue: appCoordinator.menuBarDisplayStore)
    }

    var body: some View {
        let module = displayStore.configuration.module(moduleID)

        ScrollView {
            CodexQuotaModuleSettingsView(
                module: module,
                selectedTab: $selectedTab,
                displayStore: displayStore
            )
            .padding(10)
        }
    }
}

private enum CodexQuotaModuleSettingsTab: String, CaseIterable, Identifiable {
    case module = "Module"
    case widgets = "Widgets"
    case popup = "Popup"
    case notifications = "Notifications"

    var id: String {
        rawValue
    }
}

private struct CodexQuotaModuleSettingsView: View {
    let module: MenuBarDisplayModuleConfiguration
    @Binding var selectedTab: CodexQuotaModuleSettingsTab
    @ObservedObject var displayStore: MenuBarDisplayStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            componentSelector
                .frame(height: Constants.Widget.height + (Constants.Settings.margin * 2))

            MenuBarModuleTabControl(selectedTab: $selectedTab)
            .padding(.horizontal, 10)

            tabContent
                .padding(.horizontal, 10)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var componentSelector: some View {
        MenuBarComponentSelector(
            moduleID: module.id,
            activeComponents: module.widgets.compactMap {
                MenuBarDisplayComponentCatalog.definition(for: $0)
            },
            inactiveComponents: MenuBarDisplayComponentCatalog.all.filter {
                !module.widgets.contains($0.type)
            },
            onToggle: { component in
                let isEnabled = module.widgets.contains(component.type)
                displayStore.setWidget(component.type, enabled: !isEnabled, in: module.id)
            },
            onMove: { component, target in
                displayStore.moveWidget(component.type, before: target?.type, in: module.id)
            }
        )
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .module:
            EmptyView()
        case .widgets:
            MenuBarStatsWidgetSettingsList(
                moduleID: module.id,
                widgets: module.widgets,
                mergeWidgets: module.mergeWidgets,
                onMergeWidgetsChange: { displayStore.setMergeWidgets($0, in: module.id) }
            )
            .frame(minHeight: 80)
        case .popup:
            Form {
                Toggle(
                    "Enable popup",
                    isOn: Binding(
                        get: { module.popupEnabled },
                        set: { displayStore.setPopup($0, in: module.id) }
                    )
                )
            }
            .formStyle(.grouped)
        case .notifications:
            Form {
                Toggle(
                    "Enable notifications",
                    isOn: Binding(
                        get: { module.notificationsEnabled },
                        set: { displayStore.setNotifications($0, in: module.id) }
                    )
                )
            }
            .formStyle(.grouped)
        }
    }
}

private struct MenuBarModuleTabControl: NSViewRepresentable {
    @Binding var selectedTab: CodexQuotaModuleSettingsTab

    func makeCoordinator() -> Coordinator {
        Coordinator(selectedTab: $selectedTab)
    }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let segmentedControl = NSSegmentedControl(
            labels: CodexQuotaModuleSettingsTab.allCases.map(\.rawValue),
            trackingMode: .selectOne,
            target: context.coordinator,
            action: #selector(Coordinator.switchTabs)
        )
        segmentedControl.segmentDistribution = .fillEqually
        segmentedControl.selectSegment(withTag: selectedTab.segmentIndex)
        return segmentedControl
    }

    func updateNSView(_ segmentedControl: NSSegmentedControl, context: Context) {
        context.coordinator.selectedTab = $selectedTab
        segmentedControl.selectSegment(withTag: selectedTab.segmentIndex)
    }

    final class Coordinator: NSObject {
        var selectedTab: Binding<CodexQuotaModuleSettingsTab>

        init(selectedTab: Binding<CodexQuotaModuleSettingsTab>) {
            self.selectedTab = selectedTab
        }

        @objc func switchTabs(sender: NSSegmentedControl) {
            guard CodexQuotaModuleSettingsTab.allCases.indices.contains(sender.selectedSegment) else {
                return
            }

            selectedTab.wrappedValue = CodexQuotaModuleSettingsTab.allCases[sender.selectedSegment]
        }
    }
}

private extension CodexQuotaModuleSettingsTab {
    var segmentIndex: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}

private struct MenuBarStatsWidgetSettingsList: NSViewRepresentable {
    let moduleID: MenuBarDisplayModuleID
    let widgets: [MenuBarDisplayWidgetType]
    let mergeWidgets: Bool
    let onMergeWidgetsChange: (Bool) -> Void

    func makeNSView(context: Context) -> CodexStatsWidgetSettingsHostView {
        let view = CodexStatsWidgetSettingsHostView()
        view.configure(
            moduleID: moduleID,
            widgets: widgets,
            mergeWidgets: mergeWidgets,
            onMergeWidgetsChange: onMergeWidgetsChange
        )
        return view
    }

    func updateNSView(_ view: CodexStatsWidgetSettingsHostView, context: Context) {
        view.configure(
            moduleID: moduleID,
            widgets: widgets,
            mergeWidgets: mergeWidgets,
            onMergeWidgetsChange: onMergeWidgetsChange
        )
    }
}

private struct MenuBarComponentSelector: NSViewRepresentable {
    let moduleID: MenuBarDisplayModuleID
    let activeComponents: [MenuBarDisplayComponentDefinition]
    let inactiveComponents: [MenuBarDisplayComponentDefinition]
    let onToggle: (MenuBarDisplayComponentDefinition) -> Void
    let onMove: (MenuBarDisplayComponentDefinition, MenuBarDisplayComponentDefinition?) -> Void

    func makeNSView(context: Context) -> CodexStatsWidgetSelectorHostView {
        let view = CodexStatsWidgetSelectorHostView()
        view.configure(
            moduleID: moduleID,
            activeComponents: activeComponents,
            inactiveComponents: inactiveComponents,
            onToggle: onToggle,
            onMove: onMove
        )
        return view
    }

    func updateNSView(_ view: CodexStatsWidgetSelectorHostView, context: Context) {
        view.configure(
            moduleID: moduleID,
            activeComponents: activeComponents,
            inactiveComponents: inactiveComponents,
            onToggle: onToggle,
            onMove: onMove
        )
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
                        SwiftUI.Label(appCoordinator.isLoggingIn ? "Signing in" : "Add Account", systemImage: "plus")
                    }
                    .disabled(appCoordinator.isLoggingIn)

                    Button {
                        appCoordinator.importCurrentCodexAuth()
                    } label: {
                        SwiftUI.Label("Import auth.json", systemImage: "square.and.arrow.down")
                    }

                    Button {
                        appCoordinator.revealAccountsFile()
                    } label: {
                        SwiftUI.Label("Reveal accounts.json", systemImage: "doc")
                    }

                    Button {
                        appCoordinator.refreshActiveToken()
                    } label: {
                        SwiftUI.Label(appCoordinator.isRefreshingToken ? "Refreshing" : "Refresh Token", systemImage: "key.viewfinder")
                    }
                    .disabled(accountStore.activeAccount?.kind != .chatgptOAuth || appCoordinator.isRefreshingToken)
                }

                if let error = appCoordinator.lastError {
                    SwiftUI.Label(error, systemImage: "xmark.octagon")
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if let message = appCoordinator.lastMessage {
                    SwiftUI.Label(message, systemImage: "checkmark.circle")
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
    @ObservedObject private var quotaStore: CodexQuotaStore
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
    }

    var body: some View {
        Form {
            Section("Quota") {
                SettingsValueRow(title: "5H", value: quotaStore.snapshot.fiveHourWindow)
                SettingsValueRow(title: "Weekly", value: quotaStore.snapshot.weeklyWindow)
                SettingsValueRow(title: "Reset", value: quotaStore.snapshot.resetHint)

                Button {
                    appCoordinator.refreshQuotaState()
                } label: {
                    SwiftUI.Label(appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas ? "Refreshing" : "Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas)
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
                SwiftUI.Label("Use", systemImage: "arrow.right.circle")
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
