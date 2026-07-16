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
    fileprivate static let currentAccountRowHeight: CGFloat = 54
    fileprivate static let otherAccountRowHeight: CGFloat = 90

    static func preferredSize(accountCount: Int) -> NSSize {
        let visibleOtherAccountCount = CGFloat(min(max(0, accountCount - 1), 2))
        let height = min(
            508,
            max(374, 252 + visibleOtherAccountCount * otherAccountRowHeight)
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
                    resetExpiryScale: resetExpiryScale,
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
                                resetExpiryScale: resetExpiryScale,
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
        .frame(minHeight: 54)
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
        .frame(minHeight: PanelFooterActionMetrics.groupHeight)
        .layoutPriority(1)
        .help(status.helpText)
    }

    private var footerActions: some View {
        HStack(spacing: PanelFooterActionMetrics.controlSpacing) {
            Button {
                isActionsMenuPresented = false
                appCoordinator.refreshQuotaState()
            } label: {
                HStack(spacing: 6) {
                    if isRefreshingAnyQuota {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 13, height: 13)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 13, height: 13)
                    }

                    Text(footerActionTitle)
                        .font(StatusPanelTypography.primary)
                        .lineLimit(1)
                }
                .padding(.horizontal, PanelFooterActionMetrics.controlHorizontalPadding)
                .frame(height: PanelFooterActionMetrics.controlHeight)
            }
            .buttonStyle(PanelFooterActionButtonStyle())
            .keyboardShortcut("r", modifiers: .command)
            .disabled(isRefreshingAnyQuota)
            .help(quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle)
            .accessibilityLabel(footerActionTitle)
            .accessibilityHint(quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle)

            actionsButton
        }
        .padding(.horizontal, PanelFooterActionMetrics.groupHorizontalPadding)
        .frame(height: PanelFooterActionMetrics.groupHeight)
        .panelFooterFloatingSurface()
        .fixedSize()
    }

    private var actionsButton: some View {
        Button {
            isActionsMenuPresented.toggle()
        } label: {
            PanelFooterMenuLabel(
                title: "Actions",
                systemImage: "gearshape"
            )
        }
        .buttonStyle(
            PanelFooterActionButtonStyle(
                isSelected: isActionsMenuPresented,
                cornerRadius: PanelFooterActionMetrics.controlCornerRadius
            )
        )
        .keyboardShortcut("k", modifiers: .command)
        .help("Actions")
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
                isEmphasized: false,
                helpText: "Refreshing quota data"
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
                isEmphasized: true,
                helpText: error
            )
        }

        if let error = appCoordinator.lastError {
            let isAccountRefreshError = error.hasPrefix("Some accounts could not refresh")
            return PanelFooterStatus(
                title: isAccountRefreshError ? "Some accounts could not refresh" : "Action failed",
                detail: compactFooterText(error),
                systemImage: isAccountRefreshError ? "exclamationmark.triangle.fill" : "xmark.octagon.fill",
                color: isAccountRefreshError ? .orange : .red,
                isEmphasized: true,
                helpText: error
            )
        }

        if let message = appCoordinator.lastMessage {
            let isInProgress = message == "Switching account..." || message == "Opening Codex login..."
            return PanelFooterStatus(
                title: compactFooterText(message),
                detail: nil,
                systemImage: isInProgress ? "clock.arrow.circlepath" : "checkmark.circle.fill",
                color: isInProgress ? Color.accentColor : .green,
                isEmphasized: false,
                helpText: message
            )
        }

        if let latest = snapshot.lastRefreshDate {
            return PanelFooterStatus(
                title: "Updated · \(latest.formatted(date: .omitted, time: .shortened))",
                detail: nil,
                systemImage: "clock",
                color: .secondary,
                isEmphasized: false,
                helpText: "Last successful refresh: \(latest.formatted(date: .abbreviated, time: .standard))"
            )
        }

        if let attempt = snapshot.lastAttemptDate {
            return PanelFooterStatus(
                title: "Last attempt · \(attempt.formatted(date: .omitted, time: .shortened))",
                detail: nil,
                systemImage: "clock",
                color: .secondary,
                isEmphasized: false,
                helpText: "No successful quota refresh yet"
            )
        }

        return PanelFooterStatus(
            title: "Not updated",
            detail: nil,
            systemImage: "clock",
            color: .secondary,
            isEmphasized: false,
            helpText: "Quota data has not been refreshed"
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

    private var resetExpiryScale: ResetExpiryTimelineScale {
        let now = Date()
        let activeDates = ResetExpiryTimeline
            .nextExpiryDate(for: quotaStore.snapshot.displayResetCredits(), now: now)
            .map { [$0] } ?? []
        let otherDates = otherAccounts.compactMap {
            ResetExpiryTimeline.nextExpiryDate(
                for: quotaSnapshot(for: $0).displayResetCredits(),
                now: now
            )
        }

        return ResetExpiryTimelineScale.adaptive(
            expiryDates: activeDates + otherDates,
            now: now
        )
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
    let helpText: String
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
                .help(email)
                .layoutPriority(1)

            Spacer(minLength: 8)

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .fixedSize()
                .help("Current account")
                .accessibilityLabel("Current account")
        }
        .padding(.horizontal, StatusPanelView.contentHorizontalInset)
        .frame(height: StatusPanelView.currentAccountRowHeight)
        .background(Color.accentColor.opacity(0.055))
    }
}

private struct QuickPanelIconSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let size: CGFloat
    let isPressed: Bool

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color.primary.opacity(isPressed ? 0.72 : 0.88))
            .frame(width: size, height: size)
            .background(
                Color(nsColor: .controlBackgroundColor)
                    .opacity(backgroundOpacity),
                in: Circle()
            )
            .overlay {
                Circle()
                    .strokeBorder(borderColor, lineWidth: 0.7)
            }
            .contentShape(Circle())
            .scaleEffect(isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: isPressed)
    }

    private var backgroundOpacity: Double {
        if colorScheme == .dark {
            return isPressed ? 0.72 : 0.52
        }

        return isPressed ? 0.86 : 0.68
    }

    private var borderColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.52)
    }
}

private struct QuickPanelIconButtonStyle: ButtonStyle {
    let size: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .quickPanelIconSurface(size: size, isPressed: configuration.isPressed)
    }
}

private enum PanelFooterActionMetrics {
    static let groupHeight: CGFloat = 36
    static let groupHorizontalPadding: CGFloat = 4
    static let controlHeight: CGFloat = 28
    static let controlSpacing: CGFloat = 8
    static let controlHorizontalPadding: CGFloat = 10
    static let controlCornerRadius: CGFloat = controlHeight / 2
}

private struct PanelFooterActionButtonStyle: ButtonStyle {
    var isSelected = false
    var cornerRadius: CGFloat = PanelFooterActionMetrics.controlCornerRadius

    func makeBody(configuration: Configuration) -> some View {
        PanelFooterActionButtonStyleBody(
            configuration: configuration,
            isSelected: isSelected,
            cornerRadius: cornerRadius
        )
    }
}

private struct PanelFooterActionButtonStyleBody: View {
    let configuration: ButtonStyle.Configuration
    let isSelected: Bool
    let cornerRadius: CGFloat

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false

    var body: some View {
        configuration.label
            .foregroundStyle(Color.primary.opacity(isEnabled ? 0.92 : 0.4))
            .background {
                PanelFooterControlBackground(
                    isSelected: isEnabled && (isSelected || configuration.isPressed),
                    isHovering: isEnabled && isHovering,
                    cornerRadius: cornerRadius
                )
            }
            .contentShape(
                RoundedRectangle(
                    cornerRadius: cornerRadius,
                    style: .continuous
                )
            )
            .onHover { hovering in
                isHovering = isEnabled && hovering
            }
            .onChange(of: isEnabled) {
                if !isEnabled {
                    isHovering = false
                }
            }
    }
}

private struct PanelFooterMenuLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 13, height: 13)

            Text(title)
                .font(StatusPanelTypography.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, PanelFooterActionMetrics.controlHorizontalPadding)
        .frame(height: PanelFooterActionMetrics.controlHeight)
    }
}

private struct PanelFooterControlBackground: View {
    let isSelected: Bool
    let isHovering: Bool
    let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if isSelected || isHovering {
            RoundedRectangle(
                cornerRadius: cornerRadius,
                style: .continuous
            )
            .fill(fillColor)
            .overlay {
                if isSelected {
                    RoundedRectangle(
                        cornerRadius: cornerRadius,
                        style: .continuous
                    )
                    .strokeBorder(highlightColor, lineWidth: 0.6)
                    .blendMode(.screen)
                }
            }
            .padding(.horizontal, 1)
        }
    }

    private var fillColor: Color {
        if isSelected {
            return Color.primary.opacity(colorScheme == .dark ? 0.20 : 0.12)
        }

        return Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.065)
    }

    private var highlightColor: Color {
        Color.white.opacity(colorScheme == .dark ? 0.16 : 0.50)
    }
}

private struct PanelFooterFloatingSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(
                Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.035),
                in: RoundedRectangle(
                    cornerRadius: PanelFooterActionMetrics.groupHeight / 2,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: PanelFooterActionMetrics.groupHeight / 2,
                    style: .continuous
                )
                .strokeBorder(
                    Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.055),
                    lineWidth: 0.6
                )
            }
            .contentShape(
                RoundedRectangle(
                    cornerRadius: PanelFooterActionMetrics.groupHeight / 2,
                    style: .continuous
                )
            )
    }
}

private extension View {
    func quickPanelIconSurface(size: CGFloat, isPressed: Bool = false) -> some View {
        modifier(QuickPanelIconSurfaceModifier(size: size, isPressed: isPressed))
    }

    func panelFooterFloatingSurface() -> some View {
        modifier(PanelFooterFloatingSurfaceModifier())
    }
}

private struct QuotaSummaryCard: View {
    let snapshot: CodexQuotaSnapshot
    let resetExpiryScale: ResetExpiryTimelineScale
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
                    snapshot: snapshot.displayResetCredits(),
                    scale: resetExpiryScale,
                    onOpenResetDetails: onOpenResetDetails
                )
            }
        }
        .padding(.horizontal, StatusPanelView.contentHorizontalInset)
        .padding(.vertical, 12)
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
        .help(helpText)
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

    private var helpText: String {
        guard let resetDate = meter.resetDate else {
            return "\(meter.title): \(valueText)"
        }

        return "\(meter.title): \(valueText) left, resets \(resetDate.formatted(date: .omitted, time: .standard))"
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
    private static let day: TimeInterval = 24 * 60 * 60
    private static let week: TimeInterval = 7 * day
    private static let month: TimeInterval = 30 * day
    private static let quarter: TimeInterval = 90 * day

    let duration: TimeInterval

    static func adaptive(expiryDates: [Date], now: Date = Date()) -> ResetExpiryTimelineScale {
        let furthestInterval = expiryDates
            .map { $0.timeIntervalSince(now) }
            .filter { $0 > 0 }
            .max() ?? day

        if furthestInterval <= day {
            return ResetExpiryTimelineScale(duration: day)
        }

        if furthestInterval <= week {
            return ResetExpiryTimelineScale(duration: week)
        }

        if furthestInterval <= month {
            return ResetExpiryTimelineScale(duration: month)
        }

        return ResetExpiryTimelineScale(duration: quarter)
    }

    func fraction(until date: Date, now: Date) -> CGFloat {
        CGFloat(max(0, min(1, date.timeIntervalSince(now) / duration)))
    }
}

private enum ResetExpiryTimeline {
    private static let day: TimeInterval = 24 * 60 * 60

    static func nextExpiryDate(for snapshot: CodexResetCreditsSnapshot, now: Date) -> Date? {
        if let nearest = snapshot.expiryDates
            .filter({ $0 > now })
            .min()
        {
            return nearest
        }

        guard let nextExpiryDate = snapshot.nextExpiryDate,
              nextExpiryDate > now
        else {
            return nil
        }

        return nextExpiryDate
    }

    static func urgencyColor(for date: Date?, now: Date) -> Color {
        guard let date else {
            return .secondary
        }

        let interval = date.timeIntervalSince(now)
        if interval <= day {
            return .red
        }

        if interval <= 3 * day {
            return .orange
        }

        return .green
    }

    static func detailText(for snapshot: CodexResetCreditsSnapshot, now: Date) -> String {
        guard let nextExpiryDate = nextExpiryDate(for: snapshot, now: now) else {
            return snapshot.availableCount == nil ? snapshot.statusText : "Expiration unavailable"
        }

        return "Resets \(QuotaResetDateText.compact(nextExpiryDate, now: now))"
    }

    static func helpText(for snapshot: CodexResetCreditsSnapshot, now: Date) -> String {
        guard let count = snapshot.availableCount else {
            return snapshot.statusText
        }

        guard let nextExpiryDate = nextExpiryDate(for: snapshot, now: now) else {
            return "\(count) resets available, expiration unavailable"
        }

        return "\(count) resets available, next expires \(nextExpiryDate.formatted(date: .abbreviated, time: .standard))"
    }
}

private struct ResetExpiryTimelineRing: View {
    let snapshot: CodexResetCreditsSnapshot
    let scale: ResetExpiryTimelineScale
    let now: Date

    var body: some View {
        let nextExpiryDate = ResetExpiryTimeline.nextExpiryDate(for: snapshot, now: now)
        let urgencyColor = ResetExpiryTimeline.urgencyColor(for: nextExpiryDate, now: now)
        let fraction = nextExpiryDate.map { scale.fraction(until: $0, now: now) }

        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.14), lineWidth: 5)
                .padding(2)

            if let fraction {
                Circle()
                    .trim(from: 1 - fraction, to: 1)
                    .stroke(
                        urgencyColor,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .padding(2)
            }

            Text(snapshot.availableCount.map(String.init) ?? CodexQuotaDisplayText.missingValue)
                .font(StatusPanelTypography.secondaryEmphasized)
                .foregroundStyle(
                    snapshot.availableCount == nil
                        ? Color.secondary
                        : urgencyColor
                )
                .monospacedDigit()
                .lineLimit(1)
        }
    }
}

private struct ResetExpiryTimelineBar: View {
    let snapshot: CodexResetCreditsSnapshot
    let scale: ResetExpiryTimelineScale
    let now: Date

    var body: some View {
        GeometryReader { proxy in
            let nextExpiryDate = ResetExpiryTimeline.nextExpiryDate(for: snapshot, now: now)
            let urgencyColor = ResetExpiryTimeline.urgencyColor(for: nextExpiryDate, now: now)
            let fraction = nextExpiryDate.map { scale.fraction(until: $0, now: now) }

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.14))
                    .frame(height: 4)

                if let fraction {
                    Capsule()
                        .fill(urgencyColor)
                        .frame(
                            width: max(
                                2,
                                proxy.size.width * fraction
                            ),
                            height: 4
                        )
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

private struct ResetCreditsRing: View {
    let snapshot: CodexResetCreditsSnapshot
    let scale: ResetExpiryTimelineScale
    let onOpenResetDetails: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            Button(action: onOpenResetDetails) {
                VStack(alignment: .center, spacing: 4) {
                    ResetExpiryTimelineRing(
                        snapshot: snapshot,
                        scale: scale,
                        now: context.date
                    )
                    .frame(width: 48, height: 48)

                    Text("Resets")
                        .font(StatusPanelTypography.secondaryEmphasized)
                        .lineLimit(1)

                    Text(ResetExpiryTimeline.detailText(for: snapshot, now: context.date))
                        .font(StatusPanelTypography.auxiliary)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(ResetExpiryTimeline.helpText(for: snapshot, now: context.date))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reset credits")
            .accessibilityHint("Opens this account's reset credit details in Settings")
            .accessibilityValue(ResetExpiryTimeline.helpText(for: snapshot, now: context.date))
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
    let resetExpiryScale: ResetExpiryTimelineScale
    let status: AccountSwitchStatus
    let isSwitching: Bool
    let isInteractionDisabled: Bool
    let onSwitch: () -> Void
    let onOpenResetDetails: () -> Void

    var body: some View {
        rowContent
            .help(helpText)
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
                    .help(email)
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
                    .frame(width: 30, height: 30)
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
                snapshot: quota.displayResetCredits(),
                scale: resetExpiryScale,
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
                        .frame(width: 12, height: 12)
                } else {
                    Image(systemName: actionSystemImage)
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 12, height: 12)
                }
            }
            .buttonStyle(QuickPanelIconButtonStyle(size: 30))
            .disabled(isInteractionDisabled)
            .help(switchActionHelp)
            .accessibilityLabel(switchAccessibilityLabel)
            .accessibilityHint("Makes this the current account")
        } else {
            Image(systemName: status.symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(status.color)
                .frame(width: 30, height: 30)
                .help(status.title)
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

    private var switchActionHelp: String {
        switch status {
        case .needsSignIn:
            return "Sign in again before using this account"
        case .unknown:
            return "This account cannot be switched"
        case .refreshFailed:
            return "Retry switching to this account"
        default:
            return "Switch to \(email)"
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

    private var helpText: String {
        var parts = [email]
        if status.title != "Ready" && status.title != "Needs refresh" {
            parts.append(status.title)
        }
        if let error = quota.lastError {
            parts.append("Quota refresh failed: \(error)")
        }
        return parts.joined(separator: "\n")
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
        .help(helpText)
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

    private var helpText: String {
        guard let resetDate = displayMeter.resetDate else {
            return "\(displayMeter.title): \(valueText)"
        }

        return "\(displayMeter.title): \(valueText) left, resets \(resetDate.formatted(date: .omitted, time: .standard))"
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
    let scale: ResetExpiryTimelineScale
    let onOpenResetDetails: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            Button(action: onOpenResetDetails) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("Resets")
                            .font(StatusPanelTypography.secondaryEmphasized)

                        Spacer(minLength: 6)

                        Text(snapshot.availableCount.map(String.init) ?? CodexQuotaDisplayText.missingValue)
                            .font(StatusPanelTypography.secondary)
                            .foregroundStyle(
                                snapshot.availableCount == nil
                                    ? Color.secondary
                                    : Color.primary
                            )
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    ResetExpiryTimelineBar(
                        snapshot: snapshot,
                        scale: scale,
                        now: context.date
                    )

                    Text(ResetExpiryTimeline.detailText(for: snapshot, now: context.date))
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
            .help(ResetExpiryTimeline.helpText(for: snapshot, now: context.date))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reset credits")
            .accessibilityHint("Opens this account's reset credit details in Settings")
            .accessibilityValue(ResetExpiryTimeline.helpText(for: snapshot, now: context.date))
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
