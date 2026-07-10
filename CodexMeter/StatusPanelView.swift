import SwiftUI

struct StatusPanelView: View {
    static let preferredWidth: CGFloat = 400
    static let outerCornerRadius: CGFloat = 14

    static func preferredSize(accountCount: Int) -> NSSize {
        let visibleOtherAccountCount = CGFloat(min(max(0, accountCount - 1), 4))
        let height = min(560, max(420, 360 + visibleOtherAccountCount * 56))
        return NSSize(width: preferredWidth, height: height)
    }

    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var quotaRefreshSettingsStore: QuotaRefreshSettingsStore

    @Environment(\.colorScheme) private var colorScheme

    private let onOpenSettings: () -> Void

    init(
        appCoordinator: AppCoordinator,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appCoordinator = appCoordinator
        self.onOpenSettings = onOpenSettings
        _ = onQuit
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
        _quotaRefreshSettingsStore = ObservedObject(wrappedValue: appCoordinator.quotaRefreshSettingsStore)
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(alignment: .leading, spacing: 12) {
                quotaSection
                switchSection
                messageArea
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
            if let account = accountStore.activeAccount {
                VStack(alignment: .leading, spacing: 4) {
                    Text(CodexAccountDisplay.email(for: account))
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(CodexAccountDisplay.email(for: account))

                    HStack(spacing: 6) {
                        Text(account.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        PlanBadge(plan: CodexAccountDisplay.plan(for: account, quotaPlan: quotaStore.snapshot.planType))

                        Text("Current")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Not signed in")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("Add an account to track Codex quota")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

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

    private var quotaSection: some View {
        QuotaSummaryCard(snapshot: quotaStore.snapshot) {
            appCoordinator.refreshQuotaState()
        }
    }

    private var switchSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(accountStore.activeAccount == nil ? "Accounts" : "Switch account")
                    .font(.caption.weight(.semibold))

                if !otherAccounts.isEmpty {
                    Text("\(otherAccounts.count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Text("5H")
                    .frame(width: 38, alignment: .trailing)
                Text("Week")
                    .frame(width: 42, alignment: .trailing)

                Button {
                    appCoordinator.addAccountWithOAuth()
                } label: {
                    if appCoordinator.isLoggingIn {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 26, height: 26)
                    } else {
                        Image(systemName: "plus")
                            .frame(width: 26, height: 26)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(appCoordinator.isLoggingIn)
                .help(appCoordinator.isLoggingIn ? "Signing in" : "Add Account")
                .accessibilityLabel(appCoordinator.isLoggingIn ? "Signing in" : "Add Account")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)

            if otherAccounts.isEmpty {
                EmptyStateBlock(
                    title: accountStore.accounts.isEmpty ? "No saved accounts" : "No other accounts",
                    subtitle: accountStore.accounts.isEmpty
                        ? "Add a Codex account to track quota."
                        : "Add another account to enable switching."
                )
            } else {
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
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.secondary.opacity(0.10), lineWidth: 0.8)
                )
            }
        }
    }

    @ViewBuilder
    private var messageArea: some View {
        if let error = appCoordinator.lastError, quotaStore.snapshot.lastError == nil {
            InlineStatusLabel(title: error, systemImage: "xmark.octagon", color: .red)
        } else if let message = appCoordinator.lastMessage {
            InlineStatusLabel(title: message, systemImage: "checkmark.circle", color: .secondary)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text(lastUpdatedText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer()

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

                    Text(isRefreshingAnyQuota ? "Refreshing" : "Refresh")
                }
                .frame(minWidth: 82, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .disabled(isRefreshingAnyQuota)
            .help(quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private var isRefreshingAnyQuota: Bool {
        appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas
    }

    private var lastUpdatedText: String {
        let snapshot = quotaStore.snapshot

        if let latest = snapshot.lastRefreshDate {
            let prefix = snapshot.isStale ? "Data from" : "Updated"
            return "\(prefix) \(latest.formatted(date: .omitted, time: .shortened))"
        }

        if let attempt = snapshot.lastAttemptDate {
            return "Last attempt \(attempt.formatted(date: .omitted, time: .shortened))"
        }

        return "Not updated"
    }

    private var otherAccounts: [CodexAccount] {
        guard let activeID = accountStore.document.activeAccountId else {
            return accountStore.accounts
        }

        return accountStore.accounts.filter { $0.id != activeID }
    }

    private var accountListHeight: CGFloat {
        CGFloat(min(otherAccounts.count, 4)) * 56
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

private struct QuotaSummaryCard: View {
    let snapshot: CodexQuotaSnapshot
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if snapshot.lastError != nil {
                QuotaRefreshFailureBanner(snapshot: snapshot, onRetry: onRetry)
            }

            QuotaSummaryRow(meter: snapshot.displayMeter(snapshot.fiveHourMeter))
            QuotaSummaryRow(meter: snapshot.displayMeter(snapshot.weeklyMeter))

            Divider()

            QuotaResetSummary(snapshot: snapshot.displayResetCredits())
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.secondary.opacity(0.10), lineWidth: 0.8)
        )
    }
}

private struct QuotaRefreshFailureBanner: View {
    let snapshot: CodexQuotaSnapshot
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.hasSuccessfulData ? "Refresh failed · Showing last data" : "Could not load quota")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)

                if let latest = snapshot.lastRefreshDate {
                    Text("Successful at \(latest.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 6)

            Button(action: onRetry) {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.borderless)
            .help("Retry refresh")
            .accessibilityLabel("Retry refresh")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .help(snapshot.lastError ?? "Refresh failed")
    }
}

private struct QuotaSummaryRow: View {
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(meter.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 54, alignment: .leading)

                Text(valueText)
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)

                if meter.remainingPercent != nil {
                    Text("left")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Text(resetText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            ProgressBar(percent: meter.remainingPercent)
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

        return "Resets in \(RelativeTimeFormatter.shortDuration(until: resetDate))"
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
        case "Unavailable", "Not supported":
            return "N/A"
        default:
            return text
        }
    }
}

private struct QuotaResetSummary: View {
    let snapshot: CodexResetCreditsSnapshot

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Reset credits")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Text(valueText)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)

            if let expiryText {
                Text("· \(expiryText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var valueText: String {
        snapshot.availableCount.map(String.init) ?? snapshot.statusText
    }

    private var expiryText: String? {
        snapshot.nextExpiryDate.map { "Expires in \(RelativeTimeFormatter.shortDuration(until: $0))" }
    }
}

private enum QuotaTone {
    static func color(for percent: Int?) -> Color {
        guard let percent else {
            return Color.secondary.opacity(0.28)
        }

        if percent >= 50 {
            return .green
        }

        if percent >= 20 {
            return .orange
        }

        return .red
    }
}

private struct ProgressBar: View {
    let percent: Int?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.14))
                Capsule()
                    .fill(color)
                    .frame(width: fillWidth(in: proxy.size.width))
            }
        }
        .frame(height: 6)
    }

    private var color: Color {
        QuotaTone.color(for: percent)
    }

    private func fillWidth(in width: CGFloat) -> CGFloat {
        guard let percent else {
            return max(4, width * 0.08)
        }
        return max(4, width * CGFloat(max(0, min(100, percent))) / 100)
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

    @ViewBuilder
    var body: some View {
        if status.isSwitchable {
            Button(action: onSwitch) {
                rowContent
            }
            .buttonStyle(.plain)
            .disabled(isInteractionDisabled)
            .help(helpText)
        } else {
            rowContent
                .help(helpText)
        }
    }

    private var rowContent: some View {
        HStack(spacing: 8) {
            Group {
                if isSwitching {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: status.symbolName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(status.color)
                }
            }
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
            }
            .layoutPriority(1)

            Spacer(minLength: 6)

            AccountQuotaValue(snapshot: quota, meter: quota.fiveHourMeter, width: 38)
            AccountQuotaValue(snapshot: quota, meter: quota.weeklyMeter, width: 42)

            Image(systemName: status.isSwitchable ? "chevron.right" : "exclamationmark.circle")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
                .frame(width: 26, height: 26)
        }
        .padding(.horizontal, 10)
        .frame(height: 55)
        .contentShape(Rectangle())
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

private struct AccountQuotaValue: View {
    let snapshot: CodexQuotaSnapshot
    let meter: CodexQuotaMeterSnapshot
    let width: CGFloat

    var body: some View {
        Text(valueText)
            .font(.caption.weight(.semibold))
            .foregroundStyle(textColor)
            .monospacedDigit()
            .lineLimit(1)
            .frame(width: width, alignment: .trailing)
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
        case "Unavailable", "Not supported":
            return "N/A"
        default:
            return text
        }
    }
}

private struct InlineStatusLabel: View {
    let title: String
    let systemImage: String
    var color: Color = .secondary

    var body: some View {
        SwiftUI.Label(title, systemImage: systemImage)
            .font(.caption)
            .foregroundStyle(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(title)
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
    StatusPanelView(appCoordinator: AppCoordinator(), onOpenSettings: {}, onQuit: {})
}
