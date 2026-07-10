import Combine
import SwiftUI

enum SettingsDestination: Hashable, Identifiable {
    case module(MenuBarDisplayModuleID)
    case general
    case accounts

    var id: String {
        switch self {
        case let .module(moduleID):
            return "module-\(moduleID.rawValue)"
        case .general:
            return "general"
        case .accounts:
            return "accounts"
        }
    }

    var title: String {
        switch self {
        case let .module(moduleID):
            return moduleID.title
        case .general:
            return "General"
        case .accounts:
            return "Accounts"
        }
    }

    var symbolName: String {
        switch self {
        case let .module(moduleID):
            return moduleID.settingsSymbolName
        case .general:
            return "gearshape"
        case .accounts:
            return "person.2"
        }
    }

    static let primaryDestinations: [SettingsDestination] = [
        .general,
        .accounts
    ]
}

@MainActor
final class SettingsViewState: ObservableObject {
    @Published var selectedDestination: SettingsDestination = .general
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
            List(selection: sidebarSelection) {
                ForEach(SettingsDestination.primaryDestinations) { destination in
                    SwiftUI.Label(destination.title, systemImage: destination.symbolName)
                        .tag(destination)
                        .help(destination.helpText)
                }

                Section("Modules") {
                    ForEach(displayStore.configuration.modules) { module in
                        let destination = SettingsDestination.module(module.id)
                        SwiftUI.Label(destination.title, systemImage: destination.symbolName)
                            .tag(destination)
                            .help(destination.helpText)
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .toolbar(removing: .sidebarToggle)
        .navigationSplitViewColumnWidth(sidebarWidth)
    }

    private var sidebarSelection: Binding<SettingsDestination?> {
        Binding {
            viewState.selectedDestination
        } set: { destination in
            if let destination {
                viewState.selectedDestination = destination
            }
        }
    }
}

private extension SettingsDestination {
    var helpText: String {
        switch self {
        case let .module(moduleID):
            return "Open \(moduleID.title) settings"
        case .general:
            return "Open general settings"
        case .accounts:
            return "Open account settings"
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
        case let .module(moduleID):
            ModuleSettingsDetailView(moduleID: moduleID, appCoordinator: appCoordinator)
        case .general:
            GeneralSettingsView(appCoordinator: appCoordinator)
        case .accounts:
            AccountsSettingsView(appCoordinator: appCoordinator)
        }
    }
}

private struct GeneralSettingsView: View {
    @ObservedObject private var launchAtLoginController: LaunchAtLoginController
    @ObservedObject private var authWriter: CodexAuthWriter
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var quotaRefreshSettingsStore: QuotaRefreshSettingsStore
    private let appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _launchAtLoginController = ObservedObject(wrappedValue: appCoordinator.launchAtLoginController)
        _authWriter = ObservedObject(wrappedValue: appCoordinator.authWriter)
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaRefreshSettingsStore = ObservedObject(wrappedValue: appCoordinator.quotaRefreshSettingsStore)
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

            Section("Quota Refresh") {
                Picker("Refresh button", selection: manualRefreshScope) {
                    ForEach(QuotaRefreshAccountScope.allCases) { scope in
                        Text(scope.displayName).tag(scope)
                    }
                }
                .pickerStyle(.menu)

                Picker("Auto refresh", selection: autoRefreshInterval) {
                    ForEach(QuotaAutoRefreshInterval.allCases) { interval in
                        Text(interval.displayName).tag(interval)
                    }
                }
                .pickerStyle(.menu)

                Picker("Auto refresh accounts", selection: autoRefreshScope) {
                    ForEach(QuotaRefreshAccountScope.allCases) { scope in
                        Text(scope.displayName).tag(scope)
                    }
                }
                .pickerStyle(.menu)
                .disabled(quotaRefreshSettingsStore.configuration.autoRefreshInterval == .off)
            }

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

                Text("Tokens are stored locally in JSON files with owner-only permissions.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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

    private var manualRefreshScope: Binding<QuotaRefreshAccountScope> {
        Binding {
            quotaRefreshSettingsStore.configuration.manualScope
        } set: { scope in
            quotaRefreshSettingsStore.setManualScope(scope)
        }
    }

    private var autoRefreshInterval: Binding<QuotaAutoRefreshInterval> {
        Binding {
            quotaRefreshSettingsStore.configuration.autoRefreshInterval
        } set: { interval in
            quotaRefreshSettingsStore.setAutoRefreshInterval(interval)
        }
    }

    private var autoRefreshScope: Binding<QuotaRefreshAccountScope> {
        Binding {
            quotaRefreshSettingsStore.configuration.autoRefreshScope
        } set: { scope in
            quotaRefreshSettingsStore.setAutoRefreshScope(scope)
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
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var quotaRefreshSettingsStore: QuotaRefreshSettingsStore
    @State private var expandedAccountIDs: Set<String> = []

    init(appCoordinator: AppCoordinator) {
        self.appCoordinator = appCoordinator
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
        _quotaRefreshSettingsStore = ObservedObject(wrappedValue: appCoordinator.quotaRefreshSettingsStore)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if accountStore.accounts.isEmpty {
                    AccountEmptyStateView(
                        isLoggingIn: appCoordinator.isLoggingIn,
                        onAdd: { appCoordinator.addAccountWithOAuth() },
                        onImport: { appCoordinator.importCurrentCodexAuth() }
                    )
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(orderedAccounts.enumerated()), id: \.element.id) { index, account in
                            let quota = quotaSnapshot(for: account)
                            AccountSettingsRow(
                                account: account,
                                email: CodexAccountDisplay.email(for: account),
                                plan: CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType),
                                quota: quota,
                                subscription: CodexAccountDisplay.subscriptionInfo(for: account),
                                tokenState: CodexTokenState.evaluate(auth: account.auth),
                                isActive: account.id == accountStore.document.activeAccountId,
                                isSwitching: appCoordinator.isSwitching,
                                tokenFailure: appCoordinator.tokenRefreshFailure(for: account.id),
                                needsSignIn: appCoordinator.accountNeedsSignIn(for: account.id),
                                isExpanded: expandedAccountIDs.contains(account.id),
                                onToggleDetails: { toggleDetails(for: account.id) },
                                onUse: { appCoordinator.switchToAccount(account) },
                                onRemove: { appCoordinator.removeAccount(account) }
                            )

                            if index < orderedAccounts.count - 1 {
                                Divider()
                                    .padding(.leading, 58)
                            }
                        }
                    }
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 0.8)
                    )
                }

                if let error = appCoordinator.lastError {
                    SettingsStatusMessage(text: error, systemImage: "xmark.octagon", color: .red)
                } else if let message = appCoordinator.lastMessage {
                    SettingsStatusMessage(text: message, systemImage: "checkmark.circle", color: .secondary)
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Accounts")
                    .font(.title2.weight(.semibold))

                Spacer()

                if let latestRefreshDate {
                    Text("Updated \(latestRefreshDate.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                Button {
                    appCoordinator.importCurrentCodexAuth()
                } label: {
                    SwiftUI.Label("Import auth.json", systemImage: "square.and.arrow.down")
                }

                Button {
                    appCoordinator.refreshQuotaState()
                } label: {
                    SwiftUI.Label(
                        refreshButtonTitle,
                        systemImage: appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas ? "hourglass" : "arrow.clockwise"
                    )
                }
                .disabled(appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas)

                Spacer()

                Button {
                    appCoordinator.addAccountWithOAuth()
                } label: {
                    SwiftUI.Label(appCoordinator.isLoggingIn ? "Signing in" : "Add Account", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(appCoordinator.isLoggingIn)
            }
        }
    }

    private var latestRefreshDate: Date? {
        let dates = accountStore.accounts
            .map { quotaSnapshot(for: $0).lastRefreshDate }
            .compactMap(\.self)
        return dates.max()
    }

    private var refreshButtonTitle: String {
        if appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas {
            return "Refreshing"
        }

        return quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle
    }

    private var orderedAccounts: [CodexAccount] {
        let activeID = accountStore.document.activeAccountId
        return accountStore.accounts.sorted { lhs, rhs in
            if lhs.id == activeID {
                return true
            }

            if rhs.id == activeID {
                return false
            }

            return lhs.createdAt < rhs.createdAt
        }
    }

    private func quotaSnapshot(for account: CodexAccount) -> CodexQuotaSnapshot {
        if account.id == accountStore.document.activeAccountId {
            return quotaStore.snapshot
        }

        return quotaStore.snapshot(for: account)
    }

    private func toggleDetails(for accountID: String) {
        if expandedAccountIDs.contains(accountID) {
            expandedAccountIDs.remove(accountID)
        } else {
            expandedAccountIDs.insert(accountID)
        }
    }
}

private struct AccountSettingsRow: View {
    let account: CodexAccount
    let email: String
    let plan: CodexPlan
    let quota: CodexQuotaSnapshot
    let subscription: CodexSubscriptionInfo
    let tokenState: CodexTokenState
    let isActive: Bool
    let isSwitching: Bool
    let tokenFailure: String?
    let needsSignIn: Bool
    let isExpanded: Bool
    let onToggleDetails: () -> Void
    let onUse: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Rectangle()
                    .fill(isActive ? Color.accentColor : Color.clear)
                    .frame(width: 3, height: 48)
                    .clipShape(Capsule())

                Image(systemName: isActive ? "checkmark.circle.fill" : accountIconName)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                    .frame(width: 28, height: 28)

                identityBlock

                Spacer(minLength: 12)

                actionRow
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 9)

            HStack(spacing: 12) {
                SettingsQuotaBar(title: "5H", meter: quota.displayMeter(quota.fiveHourMeter))
                SettingsQuotaBar(title: "Week", meter: quota.displayMeter(quota.weeklyMeter))
                AccountRowStatusPill(title: compactTokenStatusText, systemImage: tokenStatusIcon, color: tokenStatusColor)

                Spacer(minLength: 8)

                if let updatedText {
                    Text(updatedText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, isExpanded ? 10 : 12)

            if isExpanded {
                Divider()
                    .padding(.leading, 58)

                detailBlock
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
            }
        }
        .background(rowBackground)
    }

    private var identityBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(email)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: 6) {
                Text(account.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                SettingsPlanBadge(plan: plan)

                if isActive {
                    SettingsPill(text: "Active", color: Color.accentColor)
                }

                SettingsPill(text: account.kind == .chatgptOAuth ? "OAuth" : "API Key", color: Color(nsColor: .systemGray))
            }
        }
        .layoutPriority(1)
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            Button {
                onUse()
            } label: {
                SwiftUI.Label(isActive ? "Active" : "Use", systemImage: isActive ? "checkmark.circle" : "arrow.right.circle")
            }
            .disabled(isActive || isSwitching)

            Button {
                onToggleDetails()
            } label: {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.borderless)
            .help(isExpanded ? "Hide details" : "Show details")

            Button(role: .destructive) {
                onRemove()
            } label: {
                Image(systemName: "trash")
            }
            .help("Remove")
        }
    }

    private var detailBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            AccountDetailRow(title: "Token", value: tokenStatusText, systemImage: tokenStatusIcon, color: tokenStatusColor)
            AccountDetailRow(title: "Reset credits", value: resetCreditsText, systemImage: "arrow.counterclockwise.circle")

            if let quotaError = quota.lastError {
                SettingsStatusMessage(
                    text: quota.hasSuccessfulData ? "Quota refresh failed. Showing last successful data. \(quotaError)" : quotaError,
                    systemImage: "exclamationmark.triangle",
                    color: .orange
                )
            }

            if subscription.hasAnyValue {
                AccountDetailRow(title: "Subscription", value: subscriptionText, systemImage: "calendar.badge.checkmark")
            }

            if let tokenFailure {
                SettingsStatusMessage(
                    text: tokenFailure,
                    systemImage: "exclamationmark.triangle",
                    color: needsSignIn ? .red : .orange
                )
            }
        }
    }

    private var accountIconName: String {
        account.kind == .chatgptOAuth ? "person.crop.circle" : "key"
    }

    private var rowBackground: Color {
        isActive ? Color.accentColor.opacity(0.05) : Color.clear
    }

    private var tokenStatusText: String {
        if needsSignIn {
            return "Sign in required"
        }

        if tokenFailure != nil {
            return "Refresh failed"
        }

        if account.kind != .chatgptOAuth {
            return "Not refreshable"
        }

        if let reason = tokenState.refreshReason {
            return reason.message
        }

        if let expirationDate = tokenState.accessTokenExpirationDate {
            return "Expires \(SettingsDateText.compact(expirationDate))"
        }

        return "Ready"
    }

    private var compactTokenStatusText: String {
        if needsSignIn {
            return "Sign in"
        }

        if tokenFailure != nil {
            return "Failed"
        }

        if account.kind != .chatgptOAuth {
            return "Static"
        }

        if tokenState.needsRefresh {
            return "Refresh"
        }

        return "Ready"
    }

    private var tokenStatusIcon: String {
        if needsSignIn || tokenFailure != nil || tokenState.needsRefresh {
            return "exclamationmark.triangle"
        }

        return "checkmark.seal"
    }

    private var tokenStatusColor: Color {
        if needsSignIn {
            return Color(nsColor: .systemRed)
        }

        if tokenFailure != nil || tokenState.needsRefresh {
            return Color(nsColor: .systemOrange)
        }

        return Color.secondary
    }

    private var resetCreditsText: String {
        let resetCredits = quota.displayResetCredits()
        var parts = [resetCredits.availableCount.map { "\($0) available" } ?? resetCredits.statusText]

        if let nextExpiryDate = resetCredits.nextExpiryDate {
            parts.append("expires in \(SettingsRelativeTime.shortDuration(until: nextExpiryDate))")
        }

        return parts.joined(separator: " · ")
    }

    private var subscriptionText: String {
        if let activeUntil = subscription.activeUntil {
            return "Ends \(SettingsDateText.compact(activeUntil))"
        }

        if let lastChecked = subscription.lastChecked {
            return "Checked \(SettingsDateText.compact(lastChecked))"
        }

        if let activeStart = subscription.activeStart {
            return "Started \(SettingsDateText.compact(activeStart))"
        }

        return "Not available"
    }

    private var updatedText: String? {
        quota.lastRefreshDate.map {
            let prefix = quota.isStale ? "Data from" : "Updated"
            return "\(prefix) \($0.formatted(date: .omitted, time: .shortened))"
        }
    }
}

private struct SettingsQuotaBar: View {
    let title: String
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(valueText)
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)

                Spacer(minLength: 0)
            }

            SettingsQuotaProgressBar(percent: meter.remainingPercent)
        }
        .frame(maxWidth: 150, alignment: .leading)
        .help(helpText)
    }

    private var valueText: String {
        guard let remainingPercent = meter.remainingPercent else {
            return compactStatus(meter.statusText)
        }

        return "\(remainingPercent)%"
    }

    private var helpText: String {
        guard let resetDate = meter.resetDate else {
            return "\(title): \(valueText)"
        }

        return "\(title): \(valueText) left, resets \(resetDate.formatted(date: .omitted, time: .standard))"
    }

    private func compactStatus(_ text: String) -> String {
        switch text {
        case "Sign in to load", "Not loaded", "Awaiting update":
            return "--"
        case "Unavailable", "Not supported":
            return "N/A"
        default:
            return text
        }
    }
}

private struct SettingsQuotaProgressBar: View {
    let percent: Int?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.14))
                Capsule()
                    .fill(SettingsQuotaTone.color(for: percent))
                    .frame(width: fillWidth(in: proxy.size.width))
            }
        }
        .frame(height: 5)
    }

    private func fillWidth(in width: CGFloat) -> CGFloat {
        guard let percent else {
            return max(4, width * 0.08)
        }

        return max(4, width * CGFloat(max(0, min(100, percent))) / 100)
    }
}

private enum SettingsQuotaTone {
    static func color(for percent: Int?) -> Color {
        guard let percent else {
            return Color.secondary.opacity(0.28)
        }

        if percent >= 50 {
            return .green
        }

        if percent >= 20 {
            return .yellow
        }

        return .red
    }
}

private struct AccountRowStatusPill: View {
    let title: String
    let systemImage: String
    let color: Color

    var body: some View {
        SwiftUI.Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.10), in: Capsule())
            .overlay(Capsule().stroke(color.opacity(0.18), lineWidth: 0.8))
            .fixedSize(horizontal: true, vertical: false)
    }
}

private struct AccountDetailRow: View {
    let title: String
    let value: String
    let systemImage: String
    var color: Color = .secondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(color)
                .frame(width: 16)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)

            Text(value)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 0)
        }
    }
}

private struct AccountEmptyStateView: View {
    let isLoggingIn: Bool
    let onAdd: () -> Void
    let onImport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SwiftUI.Label("No saved accounts", systemImage: "person.crop.circle.badge.questionmark")
                .font(.headline)

            HStack(spacing: 8) {
                Button {
                    onAdd()
                } label: {
                    SwiftUI.Label(isLoggingIn ? "Signing in" : "Add Account", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoggingIn)

                Button {
                    onImport()
                } label: {
                    SwiftUI.Label("Import auth.json", systemImage: "square.and.arrow.down")
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 0.8)
        )
    }
}

private struct SettingsPlanBadge: View {
    let plan: CodexPlan

    var body: some View {
        SettingsPill(text: plan.displayName, color: color)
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

private struct SettingsPill: View {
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

private struct SettingsStatusMessage: View {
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

private enum SettingsRelativeTime {
    static func shortDuration(until date: Date, now: Date = Date()) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now)))
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let minutes = (seconds % 3_600) / 60

        if days > 0 {
            return hours > 0 ? "\(days)d \(hours)h" : "\(days)d"
        }

        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }

        return "\(max(1, minutes))m"
    }
}

private enum SettingsDateText {
    static func compact(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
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

#Preview {
    SettingsDetailPane(appCoordinator: AppCoordinator(), viewState: SettingsViewState())
}
