import SwiftUI

struct StatusPanelView: View {
    static let preferredWidth: CGFloat = 400
    static let outerCornerRadius: CGFloat = 14

    static func preferredSize(accountCount: Int) -> NSSize {
        let visibleOtherAccountCount = CGFloat(min(max(0, accountCount - 1), 2))
        let height = min(560, max(420, 350 + visibleOtherAccountCount * 82))
        return NSSize(width: preferredWidth, height: height)
    }

    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var quotaRefreshSettingsStore: QuotaRefreshSettingsStore

    @Environment(\.colorScheme) private var colorScheme

    private let onOpenSettings: () -> Void
    private let onOpenAccountResetDetails: () -> Void

    init(
        appCoordinator: AppCoordinator,
        onOpenSettings: @escaping () -> Void,
        onOpenAccountResetDetails: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appCoordinator = appCoordinator
        self.onOpenSettings = onOpenSettings
        self.onOpenAccountResetDetails = onOpenAccountResetDetails
        _ = onQuit
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
        _quotaRefreshSettingsStore = ObservedObject(wrappedValue: appCoordinator.quotaRefreshSettingsStore)
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(alignment: .leading, spacing: 12) {
                accountSection
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider()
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
            CodexPanelMaterialBackground(cornerRadius: Self.outerCornerRadius)

            Color(nsColor: colorScheme == .dark ? .controlBackgroundColor : .windowBackgroundColor)
                .opacity(colorScheme == .dark ? 0.10 : 0.06)
        }
    }

    private var panelBorderColor: Color {
        if colorScheme == .dark {
            return Color.white.opacity(0.12)
        }

        return Color.black.opacity(0.12)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("CodexMeter")
                .font(.headline)

            Spacer(minLength: 8)

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let activeAccount = accountStore.activeAccount {
                CurrentAccountRow(
                    account: activeAccount,
                    email: CodexAccountDisplay.email(for: activeAccount),
                    plan: CodexAccountDisplay.plan(for: activeAccount, quotaPlan: quotaStore.snapshot.planType)
                )

                QuotaSummaryCard(snapshot: quotaStore.snapshot, onOpenDetails: onOpenAccountResetDetails)
            } else {
                EmptyStateBlock(
                    title: "No saved accounts",
                    subtitle: "Add a Codex account to track quota."
                )
                .padding(12)
            }

            if !otherAccounts.isEmpty {
                Divider()

                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(otherAccounts.enumerated()), id: \.element.id) { index, account in
                            let quota = quotaSnapshot(for: account)
                            SwitchAccountRow(
                                account: account,
                                plan: CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType),
                                email: CodexAccountDisplay.email(for: account),
                                quota: quota,
                                status: switchStatus(for: account),
                                isSwitching: appCoordinator.switchingAccountID == account.id,
                                isInteractionDisabled: appCoordinator.isSwitching
                            ) {
                                appCoordinator.switchToAccount(account)
                            }

                            if index < otherAccounts.count - 1 {
                                Divider()
                                    .padding(.leading, 38)
                            }
                        }
                    }
                }
                .frame(height: accountListHeight)
            }
        }
        .panelSectionSurface()
    }

    private var footer: some View {
        let status = footerStatus

        return HStack(alignment: .center, spacing: 10) {
            Image(systemName: status.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(status.color)
                .frame(width: 18, height: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(status.title)
                    .font(.caption.weight(status.isEmphasized ? .semibold : .regular))
                    .foregroundStyle(status.isEmphasized ? status.color : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if let detail = status.detail {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .layoutPriority(1)
            .help(status.helpText)

            Spacer(minLength: 8)

            Button {
                appCoordinator.refreshQuotaState()
            } label: {
                HStack(spacing: 6) {
                    if isRefreshingAnyQuota {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 14, height: 14)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .frame(width: 14, height: 14)
                    }

                    Text(footerActionTitle)
                }
                .frame(minWidth: 78)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(isRefreshingAnyQuota)
            .help(quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .background(Color(nsColor: .controlBackgroundColor).opacity(colorScheme == .dark ? 0.22 : 0.42))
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
                title: "Updated \(latest.formatted(date: .omitted, time: .shortened))",
                detail: nil,
                systemImage: "clock",
                color: .secondary,
                isEmphasized: false,
                helpText: "Last successful refresh: \(latest.formatted(date: .abbreviated, time: .standard))"
            )
        }

        if let attempt = snapshot.lastAttemptDate {
            return PanelFooterStatus(
                title: "Last attempt \(attempt.formatted(date: .omitted, time: .shortened))",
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
        CGFloat(min(otherAccounts.count, 2)) * 82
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
    let plan: CodexPlan

    var body: some View {
        Text(plan.displayName)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.secondary.opacity(0.10), in: Capsule())
            .lineLimit(1)
    }
}

private struct CurrentAccountRow: View {
    let account: CodexAccount
    let email: String
    let plan: CodexPlan

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(email)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(email)

                HStack(spacing: 6) {
                    Text(account.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    PlanBadge(plan: plan)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            Text("Current")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.accentColor)
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
        .background(Color.accentColor.opacity(0.055))
    }
}

private struct PanelSectionSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.12), lineWidth: 0.8)
            }
    }
}

private extension View {
    func panelSectionSurface() -> some View {
        modifier(PanelSectionSurface())
    }
}

private struct QuotaSummaryCard: View {
    let snapshot: CodexQuotaSnapshot
    let onOpenDetails: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "gauge.with.dots.needle.33percent")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)

                Text("Usage remaining")
                    .font(.subheadline.weight(.semibold))

                Spacer()
            }
            .padding(.bottom, 12)

            HStack(spacing: 12) {
                QuotaUsageRing(meter: snapshot.displayMeter(snapshot.fiveHourMeter))
                QuotaUsageRing(meter: snapshot.displayMeter(snapshot.weeklyMeter))
            }

            Button(action: onOpenDetails) {
                QuotaResetSummary(snapshot: snapshot.displayResetCredits())
            }
            .buttonStyle(.plain)
            .help("Open reset credit details in Settings")
            .padding(.top, 16)
        }
        .padding(12)
    }
}

private struct QuotaUsageRing: View {
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        HStack(spacing: 9) {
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
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(valueColor)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 4) {
                Text(meter.title == "5H" ? "5h" : meter.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)

                Text(resetText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(helpText)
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

    private func compactStatus(_ text: String) -> String {
        switch text {
        case "Sign in to load", "Not loaded", "Awaiting update":
            return "--"
        case "Unavailable", "Not available", "Not supported":
            return "N/A"
        default:
            return text
        }
    }
}

private struct QuotaResetSummary: View {
    let snapshot: CodexResetCreditsSnapshot

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(valueText)
                .font(.subheadline)
                .lineLimit(1)

            Spacer(minLength: 8)

            if let expiryText {
                Text(expiryText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }

    private var valueText: String {
        guard let count = snapshot.availableCount else {
            return snapshot.statusText
        }

        return "\(count) reset\(count == 1 ? "" : "s") available"
    }

    private var expiryText: String? {
        snapshot.nextExpiryDate.map { "Next \(QuotaResetDateText.compact($0))" }
    }
}

private enum QuotaResetDateText {
    static func compact(_ date: Date, now: Date = Date()) -> String {
        if Calendar.current.isDate(date, inSameDayAs: now) {
            return date.formatted(date: .omitted, time: .shortened)
        }

        return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }
}

private struct SwitchAccountRow: View {
    let account: CodexAccount
    let plan: CodexPlan
    let email: String
    let quota: CodexQuotaSnapshot
    let status: AccountSwitchStatus
    let isSwitching: Bool
    let isInteractionDisabled: Bool
    let onSwitch: () -> Void

    var body: some View {
        rowContent
            .help(helpText)
    }

    private var rowContent: some View {
        HStack(spacing: 8) {
            Image(systemName: status.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(status.color)
            .frame(width: 18, height: 18)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(account.displayName)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    PlanBadge(plan: plan)
                        .fixedSize()
                }

                Text(secondaryText)
                    .font(.caption2)
                    .foregroundStyle(secondaryColor)
                    .lineLimit(1)
                    .truncationMode(.middle)

                HStack(spacing: 5) {
                    AccountQuotaBadge(label: "5h", snapshot: quota, meter: quota.fiveHourMeter)
                    AccountQuotaBadge(label: "W", snapshot: quota, meter: quota.weeklyMeter)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 6)

            Button(action: onSwitch) {
                if isSwitching {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(width: 40)
                } else {
                    Text(actionTitle)
                        .frame(width: 40)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .disabled(isInteractionDisabled || !status.isSwitchable)
            .help(switchActionHelp)
        }
        .padding(.horizontal, 10)
        .frame(height: 81)
        .contentShape(Rectangle())
    }

    private var actionTitle: String {
        switch status {
        case .refreshFailed:
            return "Retry"
        default:
            return "Use"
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

    private var secondaryText: String {
        switch status {
        case .needsSignIn, .refreshFailed:
            return status.title
        case .unknown:
            return "Not switchable · \(email)"
        case .active, .ready, .needsRefresh:
            if quota.lastError != nil {
                return "Quota refresh failed · \(email)"
            }
            return email
        }
    }

    private var secondaryColor: Color {
        switch status {
        case .needsSignIn:
            return .red
        case .refreshFailed:
            return .orange
        default:
            return quota.lastError == nil ? .secondary : .orange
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

private struct AccountQuotaBadge: View {
    let label: String
    let snapshot: CodexQuotaSnapshot
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Text(label)
                    .foregroundStyle(.secondary)

                Text(valueText)
                    .foregroundStyle(textColor)
                    .monospacedDigit()
            }

            if let resetText {
                Text(resetText)
                    .font(.system(size: 9, weight: .regular))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .font(.caption2.weight(.semibold))
        .lineLimit(1)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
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

    private var resetText: String? {
        displayMeter.resetDate.map { QuotaResetDateText.compact($0) }
    }

    private var helpText: String {
        guard let resetDate = displayMeter.resetDate else {
            return "\(displayMeter.title): \(valueText)"
        }

        return "\(displayMeter.title): \(valueText) left, resets \(resetDate.formatted(date: .omitted, time: .standard))"
    }

    private func compactStatus(_ text: String) -> String {
        switch text {
        case "Sign in to load", "Not loaded", "Awaiting update":
            return "--"
        case "Unavailable", "Not available", "Not supported":
            return "N/A"
        default:
            return text
        }
    }
}

private struct EmptyStateBlock: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private enum RelativeTimeFormatter {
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

#Preview {
    StatusPanelView(
        appCoordinator: AppCoordinator(),
        onOpenSettings: {},
        onOpenAccountResetDetails: {},
        onQuit: {}
    )
}
