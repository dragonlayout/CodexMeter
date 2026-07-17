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
    @Published var accountResetDetailsRequest: AccountResetDetailsRequest?

    func requestAccountResetDetails(accountID: String?) {
        selectedDestination = .accounts
        accountResetDetailsRequest = AccountResetDetailsRequest(accountID: accountID)
    }
}

struct AccountResetDetailsRequest: Identifiable, Equatable {
    let id = UUID()
    let accountID: String?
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
            AccountsSettingsView(appCoordinator: appCoordinator, viewState: viewState)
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

private struct OverlayVerticalScrollerConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        configureEnclosingScrollView(from: view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        configureEnclosingScrollView(from: view)
    }

    private func configureEnclosingScrollView(from view: NSView) {
        DispatchQueue.main.async {
            guard let scrollView = view.enclosingScrollView else {
                return
            }

            scrollView.scrollerStyle = .overlay
            scrollView.autohidesScrollers = true
        }
    }
}

private struct AccountsSettingsView: View {
    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var viewState: SettingsViewState
    @State private var expandedAccountIDs: Set<String> = []
    @State private var expandedResetCreditsAccountIDs: Set<String> = []

    init(appCoordinator: AppCoordinator, viewState: SettingsViewState) {
        self.appCoordinator = appCoordinator
        self.viewState = viewState
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if accountStore.accounts.isEmpty {
                        AccountEmptyStateView(
                            isLoggingIn: appCoordinator.isLoggingIn,
                            onAdd: { appCoordinator.addAccountWithOAuth() }
                        )
                    } else {
                        VStack(spacing: 10) {
                            ForEach(orderedAccounts) { account in
                                let quota = quotaSnapshot(for: account)
                                AccountSettingsRow(
                                    account: account,
                                    email: CodexAccountDisplay.email(for: account),
                                    plan: CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType),
                                    quota: quota,
                                    subscription: CodexAccountDisplay.subscriptionInfo(for: account),
                                    tokenState: CodexTokenState.evaluate(auth: account.auth),
                                    isActive: account.id == accountStore.document.activeAccountId,
                                    isSwitching: appCoordinator.switchingAccountID == account.id,
                                    isInteractionDisabled: appCoordinator.isSwitching,
                                    tokenFailure: appCoordinator.tokenRefreshFailure(for: account.id),
                                    needsSignIn: appCoordinator.accountNeedsSignIn(for: account.id),
                                    isExpanded: expandedAccountIDs.contains(account.id),
                                    isResetCreditsExpanded: expandedResetCreditsAccountIDs.contains(account.id),
                                    onToggleDetails: { toggleDetails(for: account.id) },
                                    onToggleResetCredits: { toggleResetCredits(for: account.id) },
                                    onUse: { appCoordinator.switchToAccount(account) },
                                    onRemove: { appCoordinator.removeAccount(account) }
                                )
                            }
                        }
                    }

                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(OverlayVerticalScrollerConfigurator())
            }

            Divider()

            accountListFooter
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                appCoordinator.refreshLocalState()
            }
        }
        .onReceive(viewState.$accountResetDetailsRequest.compactMap { $0 }) { request in
            openResetDetails(request)
        }
    }

    private var accountListFooter: some View {
        HStack(alignment: .center, spacing: 16) {
            if let error = appCoordinator.lastError {
                SwiftUI.Label(compactFooterText(error), systemImage: "xmark.octagon")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(error)
            } else if let message = appCoordinator.lastMessage {
                SwiftUI.Label(compactFooterText(message), systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(message)
            }

            Spacer(minLength: 12)

            if let latestRefreshDate {
                SwiftUI.Label(
                    "Latest success \(latestRefreshDate.formatted(date: .omitted, time: .shortened))",
                    systemImage: "clock"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 18)
    }

    private func compactFooterText(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
    }

    private var latestRefreshDate: Date? {
        let dates = accountStore.accounts
            .map { quotaSnapshot(for: $0).lastRefreshDate }
            .compactMap(\.self)
        return dates.max()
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
        withAnimation(.easeInOut(duration: 0.18)) {
            if expandedAccountIDs.contains(accountID) {
                expandedAccountIDs.remove(accountID)
            } else {
                expandedAccountIDs.insert(accountID)
            }
        }
    }

    private func toggleResetCredits(for accountID: String) {
        withAnimation(.easeInOut(duration: 0.18)) {
            if expandedResetCreditsAccountIDs.contains(accountID) {
                expandedResetCreditsAccountIDs.remove(accountID)
            } else {
                expandedResetCreditsAccountIDs.insert(accountID)
            }
        }
    }

    private func openResetDetails(_ request: AccountResetDetailsRequest) {
        guard let accountID = request.accountID ?? accountStore.document.activeAccountId else {
            return
        }

        withAnimation(.easeInOut(duration: 0.18)) {
            expandedAccountIDs.insert(accountID)
            expandedResetCreditsAccountIDs.insert(accountID)
        }

        Task { @MainActor in
            await Task.yield()
            if viewState.accountResetDetailsRequest?.id == request.id {
                viewState.accountResetDetailsRequest = nil
            }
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
    let isInteractionDisabled: Bool
    let tokenFailure: String?
    let needsSignIn: Bool
    let isExpanded: Bool
    let isResetCreditsExpanded: Bool
    let onToggleDetails: () -> Void
    let onToggleResetCredits: () -> Void
    let onUse: () -> Void
    let onRemove: () -> Void

    @State private var showsRemovalConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summaryRow

            if isExpanded {
                Divider()

                detailBlock
                    .padding(14)
                    .background(Color.secondary.opacity(0.035))
            }
        }
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(cardBorderColor, lineWidth: isActive ? 1.2 : 0.8)
        }
        .confirmationDialog(
            "Remove this account?",
            isPresented: $showsRemovalConfirmation,
            titleVisibility: .visible
        ) {
            Button("Remove Account", role: .destructive, action: onRemove)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("CodexMeter will remove \(email) from its saved accounts. Your ChatGPT account is not deleted.")
        }
    }

    private var summaryRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text(email)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(email)
                    .layoutPriority(1)

                Spacer(minLength: 8)

                actionRow
            }

            HStack(alignment: .top, spacing: 14) {
                identityMetadataBlock

                if !isExpanded {
                    Spacer(minLength: 12)

                    SettingsQuotaCell(title: "5H", snapshot: quota, meter: quota.fiveHourMeter)
                    SettingsQuotaCell(title: "Week", snapshot: quota, meter: quota.weeklyMeter)
                }
            }
        }
        .padding(14)
    }

    private var identityMetadataBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(identityMetadata)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            if let warning = accountWarning {
                SwiftUI.Label(warning.title, systemImage: warning.systemImage)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(warning.color)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionRow: some View {
        HStack(spacing: 6) {
            if isActive {
                Button {} label: {
                    accountActionIcon("checkmark")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
                .controlSize(.small)
                .tint(Color.accentColor)
                .help("Current account")
                .accessibilityLabel("Current account")
                .accessibilityAddTraits(.isSelected)
            } else {
                Button(action: onUse) {
                    if isSwitching {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 12, height: 12)
                    } else {
                        accountActionIcon(tokenFailure == nil ? "arrow.right" : "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .controlSize(.small)
                .disabled(isInteractionDisabled || needsSignIn)
                .help(switchAccountHelp)
                .accessibilityLabel(tokenFailure == nil ? "Switch to this account" : "Retry switching to this account")
            }

            removeAccountButton

            Button {
                onToggleDetails()
            } label: {
                accountActionIcon(isExpanded ? "chevron.up" : "chevron.down")
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .controlSize(.small)
            .help(isExpanded ? "Hide details" : "Show details")
            .accessibilityLabel(isExpanded ? "Hide account details" : "Show account details")
        }
    }

    private var detailBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsUsageLimitsCard(snapshot: quota)
            SettingsResetCreditsCard(
                snapshot: quota.displayResetCredits(),
                isExpanded: isResetCreditsExpanded,
                onToggle: onToggleResetCredits
            )

            HStack(spacing: 0) {
                AccountMetadataItem(
                    title: "Session",
                    value: tokenStatusText,
                    systemImage: tokenStatusIcon,
                    iconColor: tokenStatusColor
                )

                Divider()

                AccountMetadataItem(
                    title: "Subscription",
                    value: subscriptionText,
                    systemImage: "calendar.badge.checkmark",
                    titleHelp: subscriptionLastCheckedHelp
                )
            }
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.12), lineWidth: 0.8)
            }

            if let quotaError = quota.lastError {
                SettingsStatusMessage(
                    text: quota.hasSuccessfulData ? "Quota refresh failed. Showing last successful data. \(quotaError)" : quotaError,
                    systemImage: "exclamationmark.triangle",
                    color: .orange
                )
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

    private var removeAccountButton: some View {
        Button(role: .destructive) {
            showsRemovalConfirmation = true
        } label: {
            accountActionIcon("trash")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(.small)
        .tint(Color(nsColor: .systemRed))
        .help("Remove \(email)")
        .accessibilityLabel("Remove account")
        .accessibilityValue(email)
    }

    private func accountActionIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 11, weight: .semibold))
            .frame(width: 12, height: 12)
    }

    private var switchAccountHelp: String {
        if needsSignIn {
            return "Sign in again before switching to this account"
        }
        if tokenFailure != nil {
            return "Retry switching to this account"
        }
        return "Switch to this account"
    }

    private var cardBorderColor: Color {
        isActive ? Color.accentColor.opacity(0.42) : Color.secondary.opacity(0.12)
    }

    private var identityMetadata: String {
        var parts: [String] = []
        if account.displayName.caseInsensitiveCompare(email) != .orderedSame {
            parts.append(account.displayName)
        }
        if plan != .unknown {
            parts.append(plan.displayName)
        }
        parts.append(account.kind == .chatgptOAuth ? "OAuth" : "API Key")
        return parts.joined(separator: " · ")
    }

    private var accountWarning: (title: String, systemImage: String, color: Color)? {
        if needsSignIn {
            return ("Sign in required", "person.crop.circle.badge.exclamationmark", .red)
        }
        if tokenFailure != nil {
            return ("Session refresh failed", "exclamationmark.triangle.fill", .orange)
        }
        if quota.lastError != nil {
            return ("Quota data is stale", "exclamationmark.triangle.fill", .orange)
        }
        return nil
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

    private var tokenStatusIcon: String {
        if needsSignIn {
            return "person.crop.circle.badge.exclamationmark"
        }
        if tokenFailure != nil {
            return "exclamationmark.triangle"
        }
        if tokenState.needsRefresh {
            return "clock.arrow.circlepath"
        }
        return "checkmark.circle"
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

        return subscription.hasAnyValue ? "Available" : "Not available"
    }

    private var subscriptionLastCheckedHelp: String? {
        guard let lastChecked = subscription.lastChecked else {
            return nil
        }

        return "Last checked \(lastChecked.formatted(date: .long, time: .standard))"
    }

}

private struct SettingsUsageLimitsCard: View {
    let snapshot: CodexQuotaSnapshot

    var body: some View {
        VStack(spacing: 0) {
            SettingsUsageLimitRow(
                title: "5 hour usage limit",
                snapshot: snapshot,
                meter: snapshot.fiveHourMeter
            )

            Divider()

            SettingsUsageLimitRow(
                title: "Weekly usage limit",
                snapshot: snapshot,
                meter: snapshot.weeklyMeter
            )
        }
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.12), lineWidth: 0.8)
        }
    }
}

private struct SettingsUsageLimitRow: View {
    let title: String
    let snapshot: CodexQuotaSnapshot
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)

                Text(resetText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(minWidth: 150, maxWidth: 190, alignment: .leading)

            SettingsUsageLimitProgressBar(percent: displayMeter.remainingPercent)
                .frame(minWidth: 90, maxWidth: 190)

            Text(valueText)
                .font(.callout)
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 76, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .help(helpText)
    }

    private var displayMeter: CodexQuotaMeterSnapshot {
        snapshot.displayMeter(meter)
    }

    private var valueText: String {
        guard let remainingPercent = displayMeter.remainingPercent else {
            return compactStatus(displayMeter.statusText)
        }

        return "\(remainingPercent)% left"
    }

    private var valueColor: Color {
        guard let percent = displayMeter.remainingPercent else {
            return .secondary
        }

        if percent < 20 {
            return .red
        }

        if percent < 50 {
            return .orange
        }

        return .secondary
    }

    private var resetText: String {
        guard let resetDate = displayMeter.resetDate else {
            return displayMeter.remainingPercent == nil ? displayMeter.statusText : "Reset pending"
        }

        return "Resets \(SettingsQuotaDateText.compact(resetDate))"
    }

    private var helpText: String {
        guard let resetDate = displayMeter.resetDate else {
            return "\(title): \(valueText)"
        }

        return "\(title): \(valueText), resets \(resetDate.formatted(date: .abbreviated, time: .standard))"
    }

    private func compactStatus(_ text: String) -> String {
        switch text {
        case "Sign in to load", "Not loaded", "Awaiting update":
            return CodexQuotaDisplayText.missingValue
        case "Unavailable", "Not available", "Not supported":
            return CodexQuotaDisplayText.missingValue
        default:
            return text
        }
    }
}

private struct SettingsUsageLimitProgressBar: View {
    let percent: Int?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.14))
                Capsule()
                    .fill(fillColor)
                    .frame(width: fillWidth(in: proxy.size.width))
            }
        }
        .frame(height: 6)
    }

    private var fillColor: Color {
        guard let percent else {
            return Color.secondary.opacity(0.28)
        }

        if percent < 20 {
            return .red
        }

        if percent < 50 {
            return .orange
        }

        return .primary
    }

    private func fillWidth(in width: CGFloat) -> CGFloat {
        guard let percent else {
            return max(4, width * 0.08)
        }

        return max(4, width * CGFloat(max(0, min(100, percent))) / 100)
    }
}

private struct SettingsResetCreditsCard: View {
    let snapshot: CodexResetCreditsSnapshot
    let isExpanded: Bool
    let onToggle: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    onToggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Text("Usage limit resets")
                        .font(.callout.weight(.medium))

                    Spacer()

                    Text(availabilityText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(availabilityColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(availabilityColor.opacity(0.10), in: Capsule())

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            if isExpanded {
                Divider()

                if knownCredits.isEmpty {
                    SettingsResetCreditRow(
                        title: "Reset credits",
                        detail: expiryFallbackText
                    )
                } else {
                    ForEach(Array(knownCredits.enumerated()), id: \.offset) { index, credit in
                        SettingsResetCreditRow(
                            title: "Usage limit reset",
                            detail: creditDetail(credit)
                        )

                        if index < knownCredits.count - 1 || additionalCreditCount > 0 {
                            Divider()
                        }
                    }

                    if additionalCreditCount > 0 {
                        SettingsResetCreditRow(
                            title: "Additional reset credits",
                            detail: "\(additionalCreditCount) available · Expiration not provided"
                        )
                    }
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.12), lineWidth: 0.8)
        }
    }

    private var availabilityText: String {
        snapshot.availableCount.map { "\($0) available" } ?? snapshot.statusText
    }

    private var availabilityColor: Color {
        snapshot.availableCount == nil ? .secondary : .green
    }

    private var additionalCreditCount: Int {
        max(0, (snapshot.availableCount ?? 0) - knownCredits.count)
    }

    private var knownCredits: [CodexResetCreditSnapshot] {
        if !snapshot.credits.isEmpty {
            return snapshot.credits.sorted { $0.expiresAt < $1.expiresAt }
        }

        return snapshot.expiryDates
            .sorted()
            .map {
                CodexResetCreditSnapshot(
                    grantedAt: nil,
                    expiresAt: $0
                )
            }
    }

    private func creditDetail(_ credit: CodexResetCreditSnapshot) -> String {
        let expiryText = "Expires \(SettingsQuotaDateText.compact(credit.expiresAt))"
        guard let grantedAt = credit.grantedAt else {
            return expiryText
        }

        return "Granted \(SettingsQuotaDateText.compact(grantedAt)) · \(expiryText)"
    }

    private var expiryFallbackText: String {
        if let nextExpiryDate = snapshot.nextExpiryDate {
            return "Next expires \(SettingsQuotaDateText.compact(nextExpiryDate))"
        }

        return snapshot.statusText
    }
}

private struct SettingsResetCreditRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.callout)

            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum SettingsQuotaDateText {
    static func compact(_ date: Date, now: Date = Date()) -> String {
        if Calendar.current.isDate(date, inSameDayAs: now) {
            return date.formatted(date: .omitted, time: .shortened)
        }

        return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }
}

private struct SettingsQuotaCell: View {
    let title: String
    let snapshot: CodexQuotaSnapshot
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(valueText)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(valueColor)
                    .monospacedDigit()
                    .lineLimit(1)

                if snapshot.lastError != nil {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.orange)
                }
            }

            SettingsQuotaProgressBar(percent: displayMeter.remainingPercent)

            Text(resetText)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(width: 120, alignment: .leading)
        .help(helpText)
    }

    private var displayMeter: CodexQuotaMeterSnapshot {
        snapshot.displayMeter(meter)
    }

    private var valueText: String {
        guard let remainingPercent = displayMeter.remainingPercent else {
            return compactStatus(displayMeter.statusText)
        }

        return "\(remainingPercent)%"
    }

    private var valueColor: Color {
        guard let percent = displayMeter.remainingPercent else {
            return .secondary
        }
        if percent < 20 {
            return .red
        }
        if percent < 50 {
            return .orange
        }
        return .primary
    }

    private var resetText: String {
        guard let resetDate = displayMeter.resetDate else {
            return displayMeter.remainingPercent == nil ? displayMeter.statusText : "Reset pending"
        }
        return "Reset \(SettingsRelativeTime.shortDuration(until: resetDate))"
    }

    private var helpText: String {
        guard let resetDate = displayMeter.resetDate else {
            return "\(title): \(valueText)"
        }

        return "\(title): \(valueText) left, resets \(resetDate.formatted(date: .omitted, time: .standard))"
    }

    private func compactStatus(_ text: String) -> String {
        switch text {
        case "Sign in to load", "Not loaded", "Awaiting update":
            return CodexQuotaDisplayText.missingValue
        case "Unavailable", "Not available", "Not supported":
            return CodexQuotaDisplayText.missingValue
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
            return .primary
        }

        if percent >= 20 {
            return .orange
        }

        return .red
    }
}

private struct AccountMetadataItem: View {
    let title: String
    let value: String
    let systemImage: String
    var iconColor: Color = .secondary
    var titleHelp: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .foregroundStyle(iconColor)
                    .frame(width: 18)

                Text(title)

                if let titleHelp {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                        .help(titleHelp)
                        .accessibilityLabel("\(title) check time")
                        .accessibilityValue(titleHelp)
                }
            }
            .font(.callout.weight(.medium))

            Text(value)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(value)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AccountEmptyStateView: View {
    let isLoggingIn: Bool
    let onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.badge.questionmark")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color.secondary.opacity(0.08), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("No saved accounts")
                        .font(.headline)

                    Text("Add a Codex account to start tracking quota and enable account switching.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                Button {
                    onAdd()
                } label: {
                    SwiftUI.Label(isLoggingIn ? "Signing in" : "Add Account", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoggingIn)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 0.8)
        )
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
