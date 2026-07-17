import SwiftUI

private enum StatusPanelTypography {
    static let primarySize: CGFloat = 13
    static let secondarySize: CGFloat = 11
    static let auxiliarySize: CGFloat = 10

    static let primary = Font.system(size: primarySize, weight: .regular)
    static let primaryMedium = Font.system(size: primarySize, weight: .medium)
    static let primaryEmphasized = Font.system(size: primarySize, weight: .semibold)
    static let secondary = Font.system(size: secondarySize, weight: .regular)
    static let secondaryEmphasized = Font.system(size: secondarySize, weight: .semibold)
    static let auxiliary = Font.system(size: auxiliarySize, weight: .regular)
    static let auxiliaryEmphasized = Font.system(size: auxiliarySize, weight: .semibold)
}

struct StatusPanelView: View {
    static let preferredWidth: CGFloat = 400
    static let outerCornerRadius: CGFloat = 14
    fileprivate static let contentHorizontalInset: CGFloat = 16
    fileprivate static let currentAccountRowHeight: CGFloat = 58
    fileprivate static let otherAccountRowHeight: CGFloat = 96

    static func preferredSize(accountCount: Int) -> NSSize {
        let visibleOtherAccountCount = CGFloat(min(max(0, accountCount - 1), 2))
        let height = min(
            532,
            max(398, 264 + visibleOtherAccountCount * otherAccountRowHeight)
        )
        return NSSize(width: preferredWidth, height: height)
    }

    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var quotaRefreshSettingsStore: QuotaRefreshSettingsStore

    @Environment(\.colorScheme) private var colorScheme
    @State private var isActionsMenuPresented = false

    private let onOpenSettings: () -> Void
    private let onOpenAccountResetDetails: (String) -> Void
    private let onQuit: () -> Void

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
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
        _quotaRefreshSettingsStore = ObservedObject(wrappedValue: appCoordinator.quotaRefreshSettingsStore)
    }

    var body: some View {
        VStack(spacing: 0) {
            accountSection
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            footer
        }
        .frame(
            width: Self.preferredWidth,
            height: Self.preferredSize(accountCount: accountStore.accounts.count).height
        )
        .background(panelBackground)
        .clipShape(RoundedRectangle(cornerRadius: Self.outerCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Self.outerCornerRadius, style: .continuous)
                .strokeBorder(panelBorderColor, lineWidth: 0.8)
        }
    }

    private var panelBackground: some View {
        ZStack {
            CodexPanelMaterialBackground(
                cornerRadius: Self.outerCornerRadius,
                tintColor: panelMaterialTint
            )

            Color(nsColor: colorScheme == .dark ? .controlBackgroundColor : .windowBackgroundColor)
                .opacity(colorScheme == .dark ? 0.18 : 0.22)
        }
    }

    private var panelMaterialTint: NSColor {
        let color = colorScheme == .dark ? NSColor.controlBackgroundColor : NSColor.windowBackgroundColor
        return color.withAlphaComponent(colorScheme == .dark ? 0.18 : 0.28)
    }

    private var panelBorderColor: Color {
        if colorScheme == .dark {
            return Color.white.opacity(0.12)
        }

        return Color.black.opacity(0.12)
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let activeAccount = accountStore.activeAccount {
                CurrentAccountRow(
                    email: CodexAccountDisplay.email(for: activeAccount),
                    plan: CodexAccountDisplay.plan(for: activeAccount, quotaPlan: quotaStore.snapshot.planType)
                )

                QuotaSummaryCard(
                    snapshot: quotaStore.snapshot,
                    onOpenResetDetails: { onOpenAccountResetDetails(activeAccount.id) }
                )
            } else {
                EmptyStateBlock(
                    title: "No saved accounts",
                    subtitle: "Add a Codex account to track quota."
                )
                .padding(12)
            }

            if !otherAccounts.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(otherAccounts) { account in
                            let quota = quotaSnapshot(for: account)
                            SwitchAccountRow(
                                plan: CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType),
                                planColumnWidth: otherAccountPlanColumnWidth,
                                email: CodexAccountDisplay.email(for: account),
                                quota: quota,
                                status: switchStatus(for: account),
                                isSwitching: appCoordinator.switchingAccountID == account.id,
                                isInteractionDisabled: appCoordinator.isSwitching,
                                onSwitch: { appCoordinator.switchToAccount(account) },
                                onOpenResetDetails: { onOpenAccountResetDetails(account.id) }
                            )
                        }
                    }
                    .padding(.horizontal, Self.contentHorizontalInset)
                }
                .frame(height: accountListHeight)
            }
        }
    }

    private var footer: some View {
        let status = footerStatus

        return HStack(alignment: .center, spacing: 10) {
            footerStatusView(status)

            Spacer(minLength: 8)

            footerActions
        }
        .padding(.horizontal, Self.contentHorizontalInset)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .frame(minHeight: 58)
    }

    private func footerStatusView(_ status: PanelFooterStatus) -> some View {
        HStack(alignment: .center, spacing: 6) {
            Image(systemName: status.systemImage)
                .font(.system(size: StatusPanelTypography.secondarySize, weight: .medium))
                .foregroundStyle(
                    status.isEmphasized
                        ? status.color
                        : Color.secondary.opacity(0.88)
                )
                .frame(width: 14, height: 14)

            VStack(alignment: .leading, spacing: 1) {
                Text(status.title)
                    .font(
                        status.isEmphasized
                            ? StatusPanelTypography.secondaryEmphasized
                            : StatusPanelTypography.secondary
                    )
                    .foregroundStyle(
                        status.isEmphasized
                            ? status.color
                            : Color.secondary.opacity(0.88)
                    )
                    .lineLimit(1)
                    .truncationMode(.tail)

                if let detail = status.detail {
                    Text(detail)
                        .font(StatusPanelTypography.auxiliary)
                        .foregroundStyle(Color.secondary.opacity(0.78))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .frame(minHeight: QuickPanelActionMetrics.buttonSize)
        .layoutPriority(1)
    }

    private var footerActions: some View {
        HStack(spacing: QuickPanelActionMetrics.spacing) {
            Button {
                isActionsMenuPresented = false
                appCoordinator.refreshQuotaState()
            } label: {
                if isRefreshingAnyQuota {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(
                            width: QuickPanelActionMetrics.iconSize,
                            height: QuickPanelActionMetrics.iconSize
                        )
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(
                            width: QuickPanelActionMetrics.iconSize,
                            height: QuickPanelActionMetrics.iconSize
                        )
                }
            }
            .buttonStyle(
                QuickPanelIconButtonStyle(
                    tooltip: QuickPanelTooltipContent(
                        title: "Refresh",
                        shortcut: "⌘R"
                    )
                )
            )
            .keyboardShortcut("r", modifiers: .command)
            .disabled(isRefreshingAnyQuota)
            .accessibilityLabel(footerActionTitle)
            .accessibilityHint(quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle)

            actionsButton
        }
        .fixedSize()
    }

    private var actionsButton: some View {
        Button {
            isActionsMenuPresented.toggle()
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 11, weight: .semibold))
                .frame(
                    width: QuickPanelActionMetrics.iconSize,
                    height: QuickPanelActionMetrics.iconSize
                )
        }
        .buttonStyle(
            QuickPanelIconButtonStyle(
                isSelected: isActionsMenuPresented,
                tooltip: QuickPanelTooltipContent(
                    title: "Actions",
                    shortcut: "⌘K"
                ),
                tooltipPlacement: .aboveTrailingEdge
            )
        )
        .keyboardShortcut("k", modifiers: .command)
        .accessibilityLabel("Actions")
        .accessibilityHint("Open account and app actions")
        .background(
            StatusPanelActionMenuPresenter(
                isPresented: $isActionsMenuPresented,
                items: actionItems,
                placement: .panelFooterTopTrailing
            )
        )
        .animation(.easeOut(duration: 0.12), value: isActionsMenuPresented)
    }

    private var actionItems: [StatusPanelActionItem] {
        [
            StatusPanelActionItem(
                id: "add-account",
                title: "Add Account...",
                systemImage: "person.badge.plus",
                isEnabled: !appCoordinator.isLoggingIn
            ) {
                appCoordinator.addAccountWithOAuth()
            },
            StatusPanelActionItem(
                id: "refresh-all-accounts",
                title: "Refresh All Accounts",
                systemImage: "arrow.triangle.2.circlepath",
                isEnabled: !isRefreshingAnyQuota
            ) {
                appCoordinator.refreshAllAccountQuotaState()
            },
            StatusPanelActionItem(
                id: "account-settings",
                title: "Account Settings...",
                systemImage: "gearshape",
                startsGroup: true
            ) {
                onOpenSettings()
            },
            StatusPanelActionItem(
                id: "quit",
                title: "Quit CodexMeter",
                systemImage: "power",
                role: .destructive,
                startsGroup: true
            ) {
                onQuit()
            }
        ]
    }

    private var isRefreshingAnyQuota: Bool {
        appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas
    }

    private var footerActionTitle: String {
        if isRefreshingAnyQuota {
            return "Refreshing"
        }

        if hasQuotaRefreshError {
            return "Retry"
        }

        return "Refresh"
    }

    private var hasQuotaRefreshError: Bool {
        quotaStore.snapshot.lastError != nil
            || appCoordinator.lastError?.hasPrefix("Some accounts could not refresh") == true
    }

    private var footerStatus: PanelFooterStatus {
        let snapshot = quotaStore.snapshot

        if isRefreshingAnyQuota {
            let detail = snapshot.lastRefreshDate.map {
                "Showing data from \($0.formatted(date: .omitted, time: .shortened)) while updating"
            }
            return PanelFooterStatus(
                title: "Refreshing quotas",
                detail: detail,
                systemImage: "arrow.triangle.2.circlepath",
                color: Color.accentColor,
                isEmphasized: false
            )
        }

        if let error = snapshot.lastError {
            let detail = snapshot.lastRefreshDate.map {
                "Successful at \($0.formatted(date: .omitted, time: .shortened))"
            } ?? compactFooterText(error)
            return PanelFooterStatus(
                title: snapshot.hasSuccessfulData ? "Refresh failed · Showing last data" : "Could not load quota",
                detail: detail,
                systemImage: "exclamationmark.triangle.fill",
                color: .orange,
                isEmphasized: true
            )
        }

        if let error = appCoordinator.lastError {
            let isAccountRefreshError = error.hasPrefix("Some accounts could not refresh")
            return PanelFooterStatus(
                title: isAccountRefreshError ? "Some accounts could not refresh" : "Action failed",
                detail: compactFooterText(error),
                systemImage: isAccountRefreshError ? "exclamationmark.triangle.fill" : "xmark.octagon.fill",
                color: isAccountRefreshError ? .orange : .red,
                isEmphasized: true
            )
        }

        if let message = appCoordinator.lastMessage {
            let isInProgress = message == "Switching account..." || message == "Opening Codex login..."
            return PanelFooterStatus(
                title: compactFooterText(message),
                detail: nil,
                systemImage: isInProgress ? "clock.arrow.circlepath" : "checkmark.circle.fill",
                color: isInProgress ? Color.accentColor : .green,
                isEmphasized: false
            )
        }

        if let latest = snapshot.lastRefreshDate {
            return PanelFooterStatus(
                title: "Updated · \(latest.formatted(date: .omitted, time: .shortened))",
                detail: nil,
                systemImage: "clock",
                color: .secondary,
                isEmphasized: false
            )
        }

        if let attempt = snapshot.lastAttemptDate {
            return PanelFooterStatus(
                title: "Last attempt · \(attempt.formatted(date: .omitted, time: .shortened))",
                detail: nil,
                systemImage: "clock",
                color: .secondary,
                isEmphasized: false
            )
        }

        return PanelFooterStatus(
            title: "Not updated",
            detail: nil,
            systemImage: "clock",
            color: .secondary,
            isEmphasized: false
        )
    }

    private func compactFooterText(_ text: String, limit: Int = 110) -> String {
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        guard firstLine.count > limit else {
            return firstLine
        }
        return "\(firstLine.prefix(limit - 3))..."
    }

    private var otherAccounts: [CodexAccount] {
        guard let activeID = accountStore.document.activeAccountId else {
            return accountStore.accounts
        }

        return accountStore.accounts
            .filter { $0.id != activeID }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var accountListHeight: CGFloat {
        let visibleCount = min(otherAccounts.count, 2)
        return CGFloat(visibleCount) * Self.otherAccountRowHeight
    }

    private var otherAccountPlanColumnWidth: CGFloat {
        otherAccounts.reduce(PlanBadge.minimumColumnWidth) { width, account in
            let quota = quotaSnapshot(for: account)
            let plan = CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType)
            return max(width, PlanBadge.preferredWidth(for: plan))
        }
    }

    private func quotaSnapshot(for account: CodexAccount) -> CodexQuotaSnapshot {
        if account.id == accountStore.document.activeAccountId {
            return quotaStore.snapshot
        }

        return quotaStore.snapshot(for: account)
    }

    private func switchStatus(for account: CodexAccount) -> AccountSwitchStatus {
        if appCoordinator.accountNeedsSignIn(for: account.id),
           let failure = appCoordinator.tokenRefreshFailure(for: account.id) {
            return .needsSignIn(failure)
        }

        if account.id == accountStore.document.activeAccountId {
            return .active
        }

        if let failure = appCoordinator.tokenRefreshFailure(for: account.id) {
            return .refreshFailed(failure)
        }

        guard account.kind == .chatgptOAuth,
              account.auth.value(at: ["tokens", "refresh_token"])?.stringValue != nil
        else {
            return .unknown
        }

        return CodexTokenState.evaluate(auth: account.auth).needsRefresh ? .needsRefresh : .ready
    }
}

private enum AccountSwitchStatus: Equatable {
    case active
    case ready
    case needsRefresh
    case refreshFailed(String)
    case needsSignIn(String)
    case unknown

    var title: String {
        switch self {
        case .active:
            return "Active"
        case .ready:
            return "Ready"
        case .needsRefresh:
            return "Needs refresh"
        case .refreshFailed:
            return "Refresh failed"
        case .needsSignIn:
            return "Sign in required"
        case .unknown:
            return "Unknown"
        }
    }

    var symbolName: String {
        switch self {
        case .active:
            return "checkmark.circle.fill"
        case .ready, .needsRefresh:
            return "person.crop.circle"
        case .refreshFailed:
            return "exclamationmark.triangle.fill"
        case .needsSignIn:
            return "person.crop.circle.badge.exclamationmark"
        case .unknown:
            return "questionmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .active:
            return Color.accentColor
        case .ready, .needsRefresh:
            return .secondary
        case .refreshFailed:
            return .orange
        case .needsSignIn:
            return .red
        case .unknown:
            return .secondary
        }
    }

    var isSwitchable: Bool {
        switch self {
        case .active, .needsSignIn, .unknown:
            return false
        case .ready, .needsRefresh, .refreshFailed:
            return true
        }
    }

}

private struct PanelFooterStatus {
    let title: String
    let detail: String?
    let systemImage: String
    let color: Color
    let isEmphasized: Bool
}

private struct PlanBadge: View {
    static let minimumColumnWidth: CGFloat = 42

    let plan: CodexPlan

    var body: some View {
        Text(plan.displayName)
            .font(StatusPanelTypography.auxiliaryEmphasized)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.secondary.opacity(0.10), in: Capsule())
            .lineLimit(1)
    }

    static func preferredWidth(for plan: CodexPlan) -> CGFloat {
        let font = NSFont.systemFont(ofSize: StatusPanelTypography.auxiliarySize, weight: .semibold)
        let textWidth = (plan.displayName as NSString).size(withAttributes: [.font: font]).width
        return max(minimumColumnWidth, ceil(textWidth) + 12)
    }
}

private struct CurrentAccountRow: View {
    let email: String
    let plan: CodexPlan

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            PlanBadge(plan: plan)
                .fixedSize()

            Text(email)
                .font(StatusPanelTypography.primaryEmphasized)
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(1)

            Spacer(minLength: 8)

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .fixedSize()
                .accessibilityLabel("Current account")
        }
        .padding(.horizontal, StatusPanelView.contentHorizontalInset)
        .frame(height: StatusPanelView.currentAccountRowHeight)
        .background(Color.accentColor.opacity(0.055))
    }
}

private enum QuickPanelActionMetrics {
    static let buttonSize: CGFloat = 32
    static let iconSize: CGFloat = 12
    static let spacing: CGFloat = 8
}

private struct QuickPanelTooltipContent {
    let title: String
    let details: [String]
    let shortcut: String?

    init(
        title: String,
        details: [String] = [],
        shortcut: String? = nil
    ) {
        self.title = title
        self.details = details
        self.shortcut = shortcut
    }
}

private enum QuickPanelTooltipPlacement {
    case above
    case aboveTrailingEdge
    case leading
}

private struct QuickPanelIconButtonStyle: ButtonStyle {
    let size: CGFloat
    let isSelected: Bool
    let tooltip: QuickPanelTooltipContent?
    let tooltipPlacement: QuickPanelTooltipPlacement

    init(
        size: CGFloat = QuickPanelActionMetrics.buttonSize,
        isSelected: Bool = false,
        tooltip: QuickPanelTooltipContent? = nil,
        tooltipPlacement: QuickPanelTooltipPlacement = .above
    ) {
        self.size = size
        self.isSelected = isSelected
        self.tooltip = tooltip
        self.tooltipPlacement = tooltipPlacement
    }

    func makeBody(configuration: Configuration) -> some View {
        QuickPanelIconButtonStyleBody(
            configuration: configuration,
            size: size,
            isSelected: isSelected,
            tooltip: tooltip,
            tooltipPlacement: tooltipPlacement
        )
    }
}

private struct QuickPanelIconButtonStyleBody: View {
    let configuration: ButtonStyle.Configuration
    let size: CGFloat
    let isSelected: Bool
    let tooltip: QuickPanelTooltipContent?
    let tooltipPlacement: QuickPanelTooltipPlacement

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false
    @State private var isTooltipSuppressed = false

    var body: some View {
        configuration.label
            .foregroundStyle(Color.primary.opacity(foregroundOpacity))
            .frame(width: size, height: size)
            .background(
                backgroundColor,
                in: RoundedRectangle(
                    cornerRadius: size * 0.31,
                    style: .continuous
                )
            )
            .overlay {
                if shouldShowTooltip, let tooltip {
                    QuickPanelTooltip(content: tooltip)
                        .offset(tooltipOffset)
                        .transition(
                            .opacity.combined(
                                with: .scale(scale: 0.96, anchor: tooltipTransitionAnchor)
                            )
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(
                RoundedRectangle(
                    cornerRadius: size * 0.31,
                    style: .continuous
                )
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .zIndex(shouldShowTooltip ? 10 : 0)
            .onHover { hovering in
                isHovering = isEnabled && hovering

                if !hovering {
                    isTooltipSuppressed = false
                }
            }
            .onChange(of: configuration.isPressed) {
                if configuration.isPressed && isHovering {
                    isTooltipSuppressed = true
                }
            }
            .onChange(of: isSelected) {
                if isSelected && isHovering {
                    isTooltipSuppressed = true
                }
            }
            .onChange(of: isEnabled) {
                if !isEnabled {
                    if isHovering {
                        isTooltipSuppressed = true
                    }

                    isHovering = false
                }
            }
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.12), value: isHovering)
            .animation(.easeOut(duration: 0.12), value: isSelected)
    }

    private var shouldShowTooltip: Bool {
        isEnabled && isHovering && !isTooltipSuppressed
    }

    private var tooltipOffset: CGSize {
        switch tooltipPlacement {
        case .above:
            return CGSize(width: 0, height: -(size / 2 + 23))
        case .aboveTrailingEdge:
            return CGSize(width: -24, height: -(size / 2 + 23))
        case .leading:
            return CGSize(width: -(size / 2 + 58), height: 0)
        }
    }

    private var tooltipTransitionAnchor: UnitPoint {
        switch tooltipPlacement {
        case .above:
            return .bottom
        case .aboveTrailingEdge:
            return .bottomTrailing
        case .leading:
            return .trailing
        }
    }

    private var foregroundOpacity: Double {
        if !isEnabled {
            return 0.36
        }

        if configuration.isPressed {
            return 0.72
        }

        if isSelected || isHovering {
            return 0.86
        }

        return 0.58
    }

    private var backgroundColor: Color {
        if !isEnabled {
            return .clear
        }

        if configuration.isPressed {
            return Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.10)
        }

        if isSelected {
            return Color.primary.opacity(colorScheme == .dark ? 0.13 : 0.08)
        }

        if isHovering {
            return Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06)
        }

        return .clear
    }
}

private struct QuickPanelTooltip: View {
    let content: QuickPanelTooltipContent

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(content.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let shortcut = content.shortcut {
                    Text(shortcut)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.primary.opacity(0.82))
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .frame(height: 20)
                        .background(
                            Color.secondary.opacity(colorScheme == .dark ? 0.18 : 0.10),
                            in: Capsule()
                        )
                }
            }

            ForEach(content.details.indices, id: \.self) { index in
                Text(content.details[index])
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(minHeight: 32)
        .background(
            Color(nsColor: .windowBackgroundColor).opacity(0.98),
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(
                    Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.08),
                    lineWidth: 0.7
                )
        }
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.12),
            radius: 6,
            y: 2
        )
        .fixedSize()
    }
}

private struct QuotaSummaryCard: View {
    let snapshot: CodexQuotaSnapshot
    let onOpenResetDetails: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "gauge.with.dots.needle.33percent")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)

                Text("Usage remaining")
                    .font(StatusPanelTypography.primaryEmphasized)

                Spacer()
            }
            .padding(.bottom, 12)

            HStack(alignment: .top, spacing: 10) {
                QuotaUsageRing(meter: snapshot.displayMeter(snapshot.fiveHourMeter))
                QuotaUsageRing(meter: snapshot.displayMeter(snapshot.weeklyMeter))
                ResetCreditsRing(
                    snapshot: snapshot.resetCredits,
                    weeklyMeter: snapshot.displayMeter(snapshot.weeklyMeter),
                    weeklyMeterIsFresh: !snapshot.isStale,
                    onOpenResetDetails: onOpenResetDetails
                )
            }
        }
        .padding(.horizontal, StatusPanelView.contentHorizontalInset)
        .padding(.vertical, 14)
    }
}

private struct QuotaUsageRing: View {
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .center, spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.14), lineWidth: 5)

                if let remainingPercent = meter.remainingPercent {
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(100, remainingPercent))) / 100)
                        .stroke(
                            ringColor,
                            style: StrokeStyle(lineWidth: 5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }

                Text(valueText)
                    .font(StatusPanelTypography.secondaryEmphasized)
                    .foregroundStyle(valueColor)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .frame(width: 48, height: 48)

            Text(meter.title == "5H" ? "5h" : "Week")
                .font(StatusPanelTypography.secondaryEmphasized)
                .lineLimit(1)

            Text(resetText)
                .font(StatusPanelTypography.auxiliary)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(meter.title == "5H" ? "5 hour" : "Weekly") usage remaining")
        .accessibilityValue(accessibilityValue)
    }

    private var valueText: String {
        guard let remainingPercent = meter.remainingPercent else {
            return compactStatus(meter.statusText)
        }

        return "\(remainingPercent)%"
    }

    private var resetText: String {
        guard let resetDate = meter.resetDate else {
            return meter.remainingPercent == nil ? meter.statusText : "Reset pending"
        }

        return "Resets \(QuotaResetDateText.compact(resetDate))"
    }

    private var valueColor: Color {
        guard let percent = meter.remainingPercent else {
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

    private var ringColor: Color {
        guard let percent = meter.remainingPercent else {
            return .secondary
        }

        if percent < 20 {
            return .red
        }

        if percent < 50 {
            return .orange
        }

        return .green
    }

    private var accessibilityValue: String {
        guard let remainingPercent = meter.remainingPercent else {
            return meter.statusText
        }

        guard let resetDate = meter.resetDate else {
            return "\(remainingPercent) percent remaining"
        }

        return "\(remainingPercent) percent remaining, resets \(resetDate.formatted(date: .abbreviated, time: .shortened))"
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

private struct ResetExpiryTimelineScale: Equatable {
    private static let hour: TimeInterval = 60 * 60
    private static let day: TimeInterval = 24 * 60 * 60
    private static let month: TimeInterval = 30 * day
    private static let eventEndFraction = 0.90

    let duration: TimeInterval

    static func comparison(
        snapshot: CodexResetCreditsSnapshot,
        weeklyMeter: CodexQuotaMeterSnapshot,
        now: Date = Date()
    ) -> ResetExpiryTimelineScale {
        let eventDates = [
            ResetExpiryTimeline.nextExpiryDate(for: snapshot, now: now),
            weeklyMeter.resetDate
        ]
        .compactMap { $0 }
        let laterEventInterval = eventDates
            .map { $0.timeIntervalSince(now) }
            .filter { $0 > 0 }
            .max()

        guard let laterEventInterval else {
            return ResetExpiryTimelineScale(duration: Self.month)
        }

        return ResetExpiryTimelineScale(
            duration: max(Self.hour, laterEventInterval / Self.eventEndFraction)
        )
    }

    func visibleFraction(until date: Date, now: Date) -> CGFloat? {
        let interval = date.timeIntervalSince(now)
        guard interval >= 0, interval <= duration else {
            return nil
        }

        return CGFloat(interval / duration)
    }

    var displayName: String {
        if duration < Self.day {
            let hours = max(1, Int((duration / Self.hour).rounded()))
            return hours == 1 ? "1 hour" : "\(hours) hours"
        }

        let days = max(1, Int((duration / Self.day).rounded()))
        return days == 1 ? "24 hours" : "\(days) days"
    }
}

private struct ResetExpiryTimelineMarkerGroup: Identifiable {
    let id: Date
    let fraction: CGFloat
    let credits: [CodexResetCreditSnapshot]
    let isNearest: Bool

    var count: Int {
        credits.count
    }

    var expiryDates: [Date] {
        credits.map(\.expiresAt)
    }
}

private enum ResetCreditUrgency {
    case safe
    case attention
    case critical
    case unavailable

    var color: Color {
        switch self {
        case .safe:
            return .green
        case .attention:
            return .orange
        case .critical:
            return .red
        case .unavailable:
            return .secondary
        }
    }
}

private enum ResetExpiryTimeline {
    private static let week: TimeInterval = 7 * 24 * 60 * 60

    static func credits(
        for snapshot: CodexResetCreditsSnapshot,
        now: Date
    ) -> [CodexResetCreditSnapshot] {
        let futureCredits = snapshot.credits
            .filter { $0.expiresAt > now }
            .sorted { $0.expiresAt < $1.expiresAt }

        if !futureCredits.isEmpty {
            return futureCredits
        }

        let futureDates = snapshot.expiryDates
            .filter { $0 > now }
            .sorted()
        if !futureDates.isEmpty {
            return futureDates.map {
                CodexResetCreditSnapshot(
                    grantedAt: nil,
                    expiresAt: $0
                )
            }
        }

        guard let nextExpiryDate = snapshot.nextExpiryDate,
              nextExpiryDate > now
        else {
            return []
        }

        return [
            CodexResetCreditSnapshot(
                grantedAt: nil,
                expiresAt: nextExpiryDate
            )
        ]
    }

    static func expiryDates(for snapshot: CodexResetCreditsSnapshot, now: Date) -> [Date] {
        let futureDates = credits(for: snapshot, now: now).map(\.expiresAt)

        guard futureDates.isEmpty,
              let nextExpiryDate = snapshot.nextExpiryDate,
              nextExpiryDate > now
        else {
            return futureDates
        }

        return [nextExpiryDate]
    }

    static func nextCredit(
        for snapshot: CodexResetCreditsSnapshot,
        now: Date
    ) -> CodexResetCreditSnapshot? {
        credits(for: snapshot, now: now).first
    }

    static func nextExpiryDate(for snapshot: CodexResetCreditsSnapshot, now: Date) -> Date? {
        nextCredit(for: snapshot, now: now)?.expiresAt
            ?? expiryDates(for: snapshot, now: now).first
    }

    static func urgency(
        for snapshot: CodexResetCreditsSnapshot,
        weeklyMeter: CodexQuotaMeterSnapshot,
        weeklyMeterIsFresh: Bool,
        now: Date
    ) -> ResetCreditUrgency {
        guard let nearestCredit = nextCredit(for: snapshot, now: now) else {
            return .unavailable
        }

        let lifetimeRemaining = nearestCredit.remainingLifetimeFraction(at: now)

        guard let weeklyResetDate = weeklyMeter.resetDate,
              weeklyResetDate > now
        else {
            return lifetimeRemaining.map { $0 < 0.20 ? .attention : .unavailable }
                ?? .unavailable
        }

        let expiresBeforeWeeklyReset = nearestCredit.expiresAt <= weeklyResetDate
        if expiresBeforeWeeklyReset,
           weeklyMeterIsFresh,
           let weeklyRemainingPercent = weeklyMeter.remainingPercent
        {
            let weeklyTimeRemaining = max(
                0,
                min(1, weeklyResetDate.timeIntervalSince(now) / Self.week)
            )
            let weeklyQuotaRemaining = Double(
                max(0, min(100, weeklyRemainingPercent))
            ) / 100

            if weeklyQuotaRemaining < weeklyTimeRemaining {
                return .critical
            }
        }

        if expiresBeforeWeeklyReset || lifetimeRemaining.map({ $0 < 0.20 }) == true {
            return .attention
        }

        return lifetimeRemaining == nil ? .unavailable : .safe
    }

    static func markerGroups(
        for snapshot: CodexResetCreditsSnapshot,
        scale: ResetExpiryTimelineScale,
        now: Date
    ) -> [ResetExpiryTimelineMarkerGroup] {
        let futureCredits = credits(for: snapshot, now: now)
        guard let nearestCredit = futureCredits.first,
              let fraction = scale.visibleFraction(
                  until: nearestCredit.expiresAt,
                  now: now
              )
        else {
            return []
        }

        let nearestCredits = Array(
            futureCredits.prefix { $0.expiresAt == nearestCredit.expiresAt }
        )
        return [
            ResetExpiryTimelineMarkerGroup(
                id: nearestCredit.expiresAt,
                fraction: fraction,
                credits: nearestCredits,
                isNearest: true
            )
        ]
    }

    static func detailText(for snapshot: CodexResetCreditsSnapshot, now: Date) -> String {
        guard let nextExpiryDate = nextExpiryDate(for: snapshot, now: now) else {
            return snapshot.availableCount == nil ? snapshot.statusText : "Expiration unavailable"
        }

        return "Next expiry \(QuotaResetDateText.compact(nextExpiryDate, now: now))"
    }

    static func helpText(
        for snapshot: CodexResetCreditsSnapshot,
        scale: ResetExpiryTimelineScale,
        weeklyMeter: CodexQuotaMeterSnapshot,
        now: Date
    ) -> String {
        guard let count = snapshot.availableCount else {
            return snapshot.statusText
        }

        guard let nextExpiryDate = nextExpiryDate(for: snapshot, now: now) else {
            return "\(count) resets available, expiration unavailable"
        }

        var parts = [
            "\(count) resets available",
            "nearest expiration shown on a \(scale.displayName) timeline",
            "next expires \(nextExpiryDate.formatted(date: .abbreviated, time: .standard))"
        ]

        if let weeklyResetDate = weeklyMeter.resetDate, weeklyResetDate > now {
            let weeklyRemaining = weeklyMeter.remainingPercent.map { ", \($0) percent remaining" } ?? ""
            parts.append(
                "weekly resets \(weeklyResetDate.formatted(date: .abbreviated, time: .standard))\(weeklyRemaining)"
            )
        }

        return parts.joined(separator: ", ")
    }

    static func markerTooltipContent(
        for group: ResetExpiryTimelineMarkerGroup
    ) -> QuickPanelTooltipContent {
        let groupedDates = Dictionary(grouping: group.credits, by: \.expiresAt)
            .sorted { $0.key < $1.key }
        let lines = groupedDates.map { date, credits in
            let dateText = date.formatted(date: .abbreviated, time: .shortened)
            return credits.count == 1 ? dateText : "\(dateText) · \(credits.count) credits"
        }

        if group.count == 1, let line = lines.first {
            return QuickPanelTooltipContent(title: "Expires \(line)")
        }

        return QuickPanelTooltipContent(
            title: "\(group.count) reset credits expire",
            details: lines
        )
    }

    static func weeklyTooltipContent(
        resetDate: Date,
        remainingPercent: Int?
    ) -> QuickPanelTooltipContent {
        let details = remainingPercent.map { ["\($0)% weekly quota remaining"] } ?? []
        return QuickPanelTooltipContent(
            title: "Weekly resets \(resetDate.formatted(date: .abbreviated, time: .shortened))",
            details: details
        )
    }

    static func combinedTooltipContent(
        for group: ResetExpiryTimelineMarkerGroup,
        resetDate: Date,
        remainingPercent: Int?
    ) -> QuickPanelTooltipContent {
        let creditContent = markerTooltipContent(for: group)
        let weeklyDate = resetDate.formatted(date: .abbreviated, time: .shortened)
        var details = [creditContent.title]
        details.append(contentsOf: creditContent.details)
        details.append("Weekly resets \(weeklyDate)")
        if let remainingPercent {
            details.append("\(remainingPercent)% weekly quota remaining")
        }

        return QuickPanelTooltipContent(
            title: "Credit expiry + Weekly reset",
            details: details
        )
    }
}

private struct ResetExpiryTimelinePoint: View {
    @State private var isHovered = false

    let group: ResetExpiryTimelineMarkerGroup
    let highlightColor: Color
    let highlightsNearest: Bool

    private var markerDiameter: CGFloat {
        Self.markerDiameter(for: group)
    }

    private var markerColor: Color {
        highlightsNearest && group.isNearest
            ? highlightColor
            : Color.secondary.opacity(0.58)
    }

    static func markerDiameter(for group: ResetExpiryTimelineMarkerGroup) -> CGFloat {
        if group.count > 1 {
            return group.isNearest ? 7 : 5
        }

        return group.isNearest ? 7 : 4
    }

    var body: some View {
        Circle()
            .fill(markerColor)
            .frame(width: markerDiameter, height: markerDiameter)
            .overlay {
                if highlightsNearest && group.isNearest {
                    Circle()
                        .stroke(
                            Color(nsColor: .windowBackgroundColor),
                            lineWidth: 1.6
                        )
                } else if group.count > 1 {
                    Circle()
                        .stroke(Color.primary.opacity(0.22), lineWidth: 0.7)
                }
            }
            .scaleEffect(isHovered ? 1.8 : 1)
            .shadow(
                color: markerColor.opacity(isHovered ? 0.22 : 0),
                radius: isHovered ? 2 : 0
            )
            .frame(width: 14, height: 14)
            .contentShape(Circle())
            .overlay(alignment: .bottomTrailing) {
                if isHovered {
                    QuickPanelTooltip(
                        content: ResetExpiryTimeline.markerTooltipContent(for: group)
                    )
                    .offset(y: -20)
                    .transition(
                        .opacity.combined(
                            with: .scale(scale: 0.96, anchor: .bottomTrailing)
                        )
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .zIndex(isHovered ? 20 : 0)
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.14), value: isHovered)
    }
}

private struct WeeklyResetTimelineMarker: View {
    @State private var isHovered = false

    let resetDate: Date
    let remainingPercent: Int?

    var body: some View {
        RoundedRectangle(cornerRadius: 1.2, style: .continuous)
            .fill(Color.accentColor)
            .frame(width: 6, height: 6)
            .overlay {
                RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                    .stroke(
                        Color(nsColor: .windowBackgroundColor),
                        lineWidth: 1.4
                    )
            }
            .rotationEffect(.degrees(45))
            .scaleEffect(isHovered ? 1.4 : 1)
            .shadow(
                color: Color.accentColor.opacity(isHovered ? 0.24 : 0),
                radius: isHovered ? 2 : 0
            )
            .frame(width: 12, height: 12)
            .contentShape(Circle())
            .overlay(alignment: .bottomTrailing) {
                if isHovered {
                    QuickPanelTooltip(content: tooltipContent)
                        .offset(y: -18)
                        .transition(
                            .opacity.combined(
                                with: .scale(scale: 0.96, anchor: .bottomTrailing)
                            )
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .zIndex(isHovered ? 30 : 10)
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.14), value: isHovered)
    }

    private var tooltipContent: QuickPanelTooltipContent {
        ResetExpiryTimeline.weeklyTooltipContent(
            resetDate: resetDate,
            remainingPercent: remainingPercent
        )
    }
}

private struct PairedResetTimelineMarker: View {
    @State private var isHovered = false

    let group: ResetExpiryTimelineMarkerGroup
    let resetDate: Date
    let remainingPercent: Int?
    let creditColor: Color

    private var creditDiameter: CGFloat {
        ResetExpiryTimelinePoint.markerDiameter(for: group)
    }

    var body: some View {
        HStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                .fill(Color.accentColor)
                .frame(width: 6, height: 6)
                .overlay {
                    RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                        .stroke(
                            Color(nsColor: .windowBackgroundColor),
                            lineWidth: 1.4
                        )
                }
                .rotationEffect(.degrees(45))

            Circle()
                .fill(creditColor)
                .frame(width: creditDiameter, height: creditDiameter)
                .overlay {
                    Circle()
                        .stroke(
                            Color(nsColor: .windowBackgroundColor),
                            lineWidth: 1.6
                        )
                }
        }
        .scaleEffect(isHovered ? 1.25 : 1)
        .shadow(
            color: creditColor.opacity(isHovered ? 0.22 : 0),
            radius: isHovered ? 2 : 0
        )
        .frame(width: 22, height: 16)
        .contentShape(Capsule())
        .overlay(alignment: .bottomTrailing) {
            if isHovered {
                QuickPanelTooltip(
                    content: ResetExpiryTimeline.combinedTooltipContent(
                        for: group,
                        resetDate: resetDate,
                        remainingPercent: remainingPercent
                    )
                )
                .offset(y: -22)
                .transition(
                    .opacity.combined(
                        with: .scale(scale: 0.96, anchor: .bottomTrailing)
                    )
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .zIndex(isHovered ? 30 : 10)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.14), value: isHovered)
    }
}

private struct ResetExpiryTimelineRing: View {
    private static let lineWidth: CGFloat = 5
    private static let gapAngle = 40.0
    private static let startAngle = 90.0 + gapAngle / 2
    private static let sweepAngle = 360.0 - gapAngle
    private static let arcFraction = CGFloat(sweepAngle / 360)

    let snapshot: CodexResetCreditsSnapshot
    let weeklyMeter: CodexQuotaMeterSnapshot
    let weeklyMeterIsFresh: Bool
    let scale: ResetExpiryTimelineScale
    let now: Date

    var body: some View {
        GeometryReader { proxy in
            let radius = max(0, min(proxy.size.width, proxy.size.height) / 2)
            let markerGroups = ResetExpiryTimeline.markerGroups(
                for: snapshot,
                scale: scale,
                now: now
            )
            let urgency = ResetExpiryTimeline.urgency(
                for: snapshot,
                weeklyMeter: weeklyMeter,
                weeklyMeterIsFresh: weeklyMeterIsFresh,
                now: now
            )
            let nearestFraction = markerGroups.first?.fraction
            let weeklyResetDate = weeklyMeter.resetDate
            let weeklyResetFraction = weeklyResetDate.flatMap {
                scale.visibleFraction(until: $0, now: now)
            }
            let weeklyCollisionID = weeklyResetFraction.flatMap {
                collidingGroupID(
                    markerGroups: markerGroups,
                    weeklyFraction: $0,
                    size: proxy.size,
                    radius: radius
                )
            }

            ZStack {
                Circle()
                    .trim(from: 0, to: Self.arcFraction)
                    .stroke(
                        Color.secondary.opacity(0.14),
                        style: StrokeStyle(
                            lineWidth: Self.lineWidth,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(Self.startAngle))
                    .allowsHitTesting(false)

                if let nearestFraction {
                    Circle()
                        .trim(
                            from: 0,
                            to: Self.arcFraction * nearestFraction
                        )
                        .stroke(
                            urgency.color,
                            style: StrokeStyle(
                                lineWidth: Self.lineWidth,
                                lineCap: .round
                            )
                        )
                        .rotationEffect(.degrees(Self.startAngle))
                        .allowsHitTesting(false)
                }

                if weeklyCollisionID == nil,
                   let weeklyResetFraction,
                   let weeklyResetDate
                {
                    WeeklyResetTimelineMarker(
                        resetDate: weeklyResetDate,
                        remainingPercent: weeklyMeter.remainingPercent
                    )
                    .position(
                        markerPosition(
                            fraction: weeklyResetFraction,
                            size: proxy.size,
                            radius: radius
                        )
                    )
                    .zIndex(10)
                }

                ForEach(markerGroups) { group in
                    if group.id == weeklyCollisionID,
                       let weeklyResetDate
                    {
                        PairedResetTimelineMarker(
                            group: group,
                            resetDate: weeklyResetDate,
                            remainingPercent: weeklyMeter.remainingPercent,
                            creditColor: group.isNearest
                                ? urgency.color
                                : Color.secondary.opacity(0.58)
                        )
                        .position(
                            markerPosition(
                                fraction: group.fraction,
                                size: proxy.size,
                                radius: radius
                            )
                        )
                        .zIndex(20)
                    } else {
                        ResetExpiryTimelinePoint(
                            group: group,
                            highlightColor: urgency.color,
                            highlightsNearest: true
                        )
                        .position(
                            markerPosition(
                                fraction: group.fraction,
                                size: proxy.size,
                                radius: radius
                            )
                        )
                        .zIndex(group.isNearest ? 3 : 2)
                    }
                }

                Text(snapshot.availableCount.map(String.init) ?? CodexQuotaDisplayText.missingValue)
                    .font(StatusPanelTypography.secondaryEmphasized)
                    .foregroundStyle(
                        snapshot.availableCount == nil
                            ? Color.secondary
                            : Color.primary
                    )
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
    }

    private func markerPosition(fraction: CGFloat, size: CGSize, radius: CGFloat) -> CGPoint {
        let angle = (
            Self.startAngle
                + Double(fraction) * Self.sweepAngle
        ) * .pi / 180

        return CGPoint(
            x: size.width / 2 + CGFloat(cos(angle)) * radius,
            y: size.height / 2 + CGFloat(sin(angle)) * radius
        )
    }

    private func collidingGroupID(
        markerGroups: [ResetExpiryTimelineMarkerGroup],
        weeklyFraction: CGFloat,
        size: CGSize,
        radius: CGFloat
    ) -> Date? {
        let weeklyPosition = markerPosition(
            fraction: weeklyFraction,
            size: size,
            radius: radius
        )
        let closest = markerGroups
            .map { group in
                let creditPosition = markerPosition(
                    fraction: group.fraction,
                    size: size,
                    radius: radius
                )
                return (
                    id: group.id,
                    distance: hypot(
                        creditPosition.x - weeklyPosition.x,
                        creditPosition.y - weeklyPosition.y
                    )
                )
            }
            .min { $0.distance < $1.distance }

        guard let closest, closest.distance < 14 else {
            return nil
        }

        return closest.id
    }
}

private struct ResetExpiryTimelineBar: View {
    let snapshot: CodexResetCreditsSnapshot
    let weeklyMeter: CodexQuotaMeterSnapshot
    let weeklyMeterIsFresh: Bool
    let scale: ResetExpiryTimelineScale
    let now: Date

    var body: some View {
        GeometryReader { proxy in
            let markerGroups = ResetExpiryTimeline.markerGroups(
                for: snapshot,
                scale: scale,
                now: now
            )
            let urgency = ResetExpiryTimeline.urgency(
                for: snapshot,
                weeklyMeter: weeklyMeter,
                weeklyMeterIsFresh: weeklyMeterIsFresh,
                now: now
            )
            let nearestFraction = markerGroups.first?.fraction
            let weeklyResetDate = weeklyMeter.resetDate
            let weeklyResetFraction = weeklyResetDate.flatMap {
                scale.visibleFraction(until: $0, now: now)
            }
            let weeklyCollisionID = weeklyResetFraction.flatMap {
                collidingGroupID(
                    markerGroups: markerGroups,
                    weeklyFraction: $0,
                    width: proxy.size.width
                )
            }

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.14))
                    .frame(height: 4)
                    .allowsHitTesting(false)

                if let nearestFraction {
                    Capsule()
                        .fill(urgency.color)
                        .frame(
                            width: markerX(
                                fraction: nearestFraction,
                                width: proxy.size.width
                            ),
                            height: 4
                        )
                        .allowsHitTesting(false)
                }

                if weeklyCollisionID == nil,
                   let weeklyResetFraction,
                   let weeklyResetDate
                {
                    WeeklyResetTimelineMarker(
                        resetDate: weeklyResetDate,
                        remainingPercent: weeklyMeter.remainingPercent
                    )
                    .position(
                        x: markerX(
                            fraction: weeklyResetFraction,
                            width: proxy.size.width
                        ),
                        y: proxy.size.height / 2
                    )
                    .zIndex(10)
                }

                ForEach(markerGroups) { group in
                    if group.id == weeklyCollisionID,
                       let weeklyResetDate
                    {
                        PairedResetTimelineMarker(
                            group: group,
                            resetDate: weeklyResetDate,
                            remainingPercent: weeklyMeter.remainingPercent,
                            creditColor: group.isNearest
                                ? urgency.color
                                : Color.secondary.opacity(0.58)
                        )
                        .position(
                            x: markerX(
                                fraction: group.fraction,
                                width: proxy.size.width
                            ),
                            y: proxy.size.height / 2
                        )
                        .zIndex(20)
                    } else {
                        ResetExpiryTimelinePoint(
                            group: group,
                            highlightColor: urgency.color,
                            highlightsNearest: true
                        )
                        .position(
                            x: markerX(
                                fraction: group.fraction,
                                width: proxy.size.width
                            ),
                            y: proxy.size.height / 2
                        )
                        .zIndex(group.isNearest ? 3 : 2)
                    }
                }
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    private func markerX(fraction: CGFloat, width: CGFloat) -> CGFloat {
        min(max(4, width * fraction), max(4, width - 4))
    }

    private func collidingGroupID(
        markerGroups: [ResetExpiryTimelineMarkerGroup],
        weeklyFraction: CGFloat,
        width: CGFloat
    ) -> Date? {
        let weeklyX = markerX(fraction: weeklyFraction, width: width)
        let closest = markerGroups
            .map {
                (
                    id: $0.id,
                    distance: abs(markerX(fraction: $0.fraction, width: width) - weeklyX)
                )
            }
            .min { $0.distance < $1.distance }

        guard let closest, closest.distance < 14 else {
            return nil
        }

        return closest.id
    }
}

private struct ResetCreditsRing: View {
    let snapshot: CodexResetCreditsSnapshot
    let weeklyMeter: CodexQuotaMeterSnapshot
    let weeklyMeterIsFresh: Bool
    let onOpenResetDetails: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let displaySnapshot = snapshot.displaySnapshot(at: context.date)
            let scale = ResetExpiryTimelineScale.comparison(
                snapshot: displaySnapshot,
                weeklyMeter: weeklyMeter,
                now: context.date
            )

            Button(action: onOpenResetDetails) {
                VStack(alignment: .center, spacing: 4) {
                    ResetExpiryTimelineRing(
                        snapshot: displaySnapshot,
                        weeklyMeter: weeklyMeter,
                        weeklyMeterIsFresh: weeklyMeterIsFresh,
                        scale: scale,
                        now: context.date
                    )
                    .frame(width: 48, height: 48)

                    Text("Resets")
                        .font(StatusPanelTypography.secondaryEmphasized)
                        .lineLimit(1)

                    Text(ResetExpiryTimeline.detailText(for: displaySnapshot, now: context.date))
                        .font(StatusPanelTypography.auxiliary)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reset credits")
            .accessibilityHint("Opens this account's reset credit details in Settings")
            .accessibilityValue(
                ResetExpiryTimeline.helpText(
                    for: displaySnapshot,
                    scale: scale,
                    weeklyMeter: weeklyMeter,
                    now: context.date
                )
            )
        }
    }
}

private enum QuotaResetDateText {
    static func compact(_ date: Date, now: Date = Date()) -> String {
        let interval = date.timeIntervalSince(now)
        if interval > 0, interval < 24 * 60 * 60 {
            return date.formatted(date: .omitted, time: .shortened)
        }

        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}

private struct SwitchAccountRow: View {
    let plan: CodexPlan
    let planColumnWidth: CGFloat
    let email: String
    let quota: CodexQuotaSnapshot
    let status: AccountSwitchStatus
    let isSwitching: Bool
    let isInteractionDisabled: Bool
    let onSwitch: () -> Void
    let onOpenResetDetails: () -> Void

    var body: some View {
        rowContent
    }

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                PlanBadge(plan: plan)
                    .fixedSize()
                    .frame(width: planColumnWidth, alignment: .leading)

                Text(email)
                    .font(StatusPanelTypography.primaryMedium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .layoutPriority(1)

                if showsInlineWarning {
                    Image(systemName: status.symbolName)
                        .font(StatusPanelTypography.auxiliaryEmphasized)
                        .foregroundStyle(status.color)
                        .fixedSize()
                        .accessibilityHidden(true)
                }

                Spacer(minLength: 4)

                switchAction
                    .frame(
                        width: QuickPanelActionMetrics.buttonSize,
                        height: QuickPanelActionMetrics.buttonSize
                    )
                    .fixedSize()
            }

            quotaStrip
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
        .frame(height: StatusPanelView.otherAccountRowHeight)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private var quotaStrip: some View {
        HStack(alignment: .top, spacing: 10) {
            AccountQuotaMetric(label: "5h", snapshot: quota, meter: quota.fiveHourMeter)
            AccountQuotaMetric(label: "Week", snapshot: quota, meter: quota.weeklyMeter)
            AccountResetCreditsMetric(
                snapshot: quota.resetCredits,
                weeklyMeter: quota.displayMeter(quota.weeklyMeter),
                weeklyMeterIsFresh: !quota.isStale,
                onOpenResetDetails: onOpenResetDetails
            )
        }
        .frame(maxWidth: .infinity)
        .frame(height: 38)
    }

    @ViewBuilder
    private var switchAction: some View {
        if status.isSwitchable {
            Button(action: onSwitch) {
                if isSwitching {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(
                            width: QuickPanelActionMetrics.iconSize,
                            height: QuickPanelActionMetrics.iconSize
                        )
                } else {
                    Image(systemName: actionSystemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .frame(
                            width: QuickPanelActionMetrics.iconSize,
                            height: QuickPanelActionMetrics.iconSize
                        )
                }
            }
            .buttonStyle(
                QuickPanelIconButtonStyle(
                    tooltip: QuickPanelTooltipContent(title: switchTooltipTitle),
                    tooltipPlacement: .leading
                )
            )
            .disabled(isInteractionDisabled)
            .accessibilityLabel(switchAccessibilityLabel)
            .accessibilityHint("Makes this the current account")
        } else {
            Image(systemName: status.symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(status.color)
                .frame(
                    width: QuickPanelActionMetrics.buttonSize,
                    height: QuickPanelActionMetrics.buttonSize
                )
                .accessibilityLabel("\(email), \(status.title)")
        }
    }

    private var actionSystemImage: String {
        switch status {
        case .refreshFailed:
            return "arrow.clockwise"
        default:
            return "arrow.left.arrow.right"
        }
    }

    private var switchAccessibilityLabel: String {
        switch status {
        case .refreshFailed:
            return "Retry switching to \(email)"
        default:
            return "Switch to \(email)"
        }
    }

    private var switchTooltipTitle: String {
        switch status {
        case .refreshFailed:
            return "Retry switch"
        default:
            return "Switch account"
        }
    }

    private var showsInlineWarning: Bool {
        switch status {
        case .refreshFailed:
            return true
        case .active, .ready, .needsRefresh:
            return quota.lastError != nil
        case .needsSignIn, .unknown:
            return false
        }
    }

}

private struct AccountQuotaMetric: View {
    let label: String
    let snapshot: CodexQuotaSnapshot
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(label)
                    .font(StatusPanelTypography.secondaryEmphasized)

                Spacer(minLength: 6)

                Text(valueText)
                    .font(StatusPanelTypography.secondary)
                    .foregroundStyle(textColor)
                    .monospacedDigit()
            }

            AccountQuotaProgressBar(percent: displayMeter.remainingPercent)

            Text(resetText)
                .font(StatusPanelTypography.auxiliary)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 38, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) usage remaining")
        .accessibilityValue(accessibilityValue)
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

    private var textColor: Color {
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

        return "Resets \(QuotaResetDateText.compact(resetDate))"
    }

    private var accessibilityValue: String {
        guard let remainingPercent = displayMeter.remainingPercent else {
            return displayMeter.statusText
        }

        guard let resetDate = displayMeter.resetDate else {
            return "\(remainingPercent) percent remaining"
        }

        return "\(remainingPercent) percent remaining, resets \(resetDate.formatted(date: .abbreviated, time: .shortened))"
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

private struct AccountQuotaProgressBar: View {
    let percent: Int?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.14))

                if let percent {
                    Capsule()
                        .fill(fillColor(for: percent))
                        .frame(width: fillWidth(in: proxy.size.width, percent: percent))
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    private func fillColor(for percent: Int) -> Color {
        if percent < 20 {
            return .red
        }

        if percent < 50 {
            return .orange
        }

        return .green
    }

    private func fillWidth(in width: CGFloat, percent: Int) -> CGFloat {
        width * CGFloat(max(0, min(100, percent))) / 100
    }
}

private struct AccountResetCreditsMetric: View {
    let snapshot: CodexResetCreditsSnapshot
    let weeklyMeter: CodexQuotaMeterSnapshot
    let weeklyMeterIsFresh: Bool
    let onOpenResetDetails: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let displaySnapshot = snapshot.displaySnapshot(at: context.date)
            let scale = ResetExpiryTimelineScale.comparison(
                snapshot: displaySnapshot,
                weeklyMeter: weeklyMeter,
                now: context.date
            )

            Button(action: onOpenResetDetails) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("Resets")
                            .font(StatusPanelTypography.secondaryEmphasized)

                        Spacer(minLength: 6)

                        Text(displaySnapshot.availableCount.map(String.init) ?? CodexQuotaDisplayText.missingValue)
                            .font(StatusPanelTypography.secondary)
                            .foregroundStyle(
                                displaySnapshot.availableCount == nil
                                    ? Color.secondary
                                    : Color.primary
                            )
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    ResetExpiryTimelineBar(
                        snapshot: displaySnapshot,
                        weeklyMeter: weeklyMeter,
                        weeklyMeterIsFresh: weeklyMeterIsFresh,
                        scale: scale,
                        now: context.date
                    )

                    Text(ResetExpiryTimeline.detailText(for: displaySnapshot, now: context.date))
                        .font(StatusPanelTypography.auxiliary)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 38, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reset credits")
            .accessibilityHint("Opens this account's reset credit details in Settings")
            .accessibilityValue(
                ResetExpiryTimeline.helpText(
                    for: displaySnapshot,
                    scale: scale,
                    weeklyMeter: weeklyMeter,
                    now: context.date
                )
            )
        }
    }
}

private struct EmptyStateBlock: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(StatusPanelTypography.primaryEmphasized)
            Text(subtitle)
                .font(StatusPanelTypography.secondary)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

#Preview {
    StatusPanelView(
        appCoordinator: AppCoordinator(),
        onOpenSettings: {},
        onOpenAccountResetDetails: { _ in },
        onQuit: {}
    )
}
