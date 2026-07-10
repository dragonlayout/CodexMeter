import SwiftUI

struct StatusPanelView: View {
    static let preferredSize = NSSize(width: 390, height: 520)
    static let outerCornerRadius: CGFloat = 14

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
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    quotaSection
                    switchSection
                    messageArea
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            Divider()
            footer
        }
        .frame(width: Self.preferredSize.width, height: Self.preferredSize.height)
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
        HStack(spacing: 12) {
            if let account = accountStore.activeAccount {
                IdentityGlyph(systemName: "checkmark.circle.fill", color: Color.accentColor)

                VStack(alignment: .leading, spacing: 5) {
                    Text(CodexAccountDisplay.email(for: account))
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    HStack(spacing: 6) {
                        PlanBadge(plan: CodexAccountDisplay.plan(for: account, quotaPlan: quotaStore.snapshot.planType))
                        Text(account.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            } else {
                IdentityGlyph(systemName: "person.crop.circle.badge.questionmark", color: Color.secondary)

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
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .help("Settings")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private var quotaSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Quota", systemImage: "gauge.with.dots.needle.50percent")

            QuotaSummaryCard(snapshot: quotaStore.snapshot)
        }
    }

    private var switchSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeader(title: "Accounts", systemImage: "arrow.triangle.2.circlepath")
                Spacer()

                Button {
                    appCoordinator.addAccountWithOAuth()
                } label: {
                    SwiftUI.Label(appCoordinator.isLoggingIn ? "Signing in" : "Add Account", systemImage: "plus")
                }
                .controlSize(.small)
                .disabled(appCoordinator.isLoggingIn)
            }

            if accountStore.accounts.isEmpty {
                EmptyStateBlock(
                    title: "No saved accounts",
                    subtitle: "Add a Codex account to enable switching."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(accountStore.accounts.enumerated()), id: \.element.id) { index, account in
                        let quota = quotaSnapshot(for: account)
                        SwitchAccountRow(
                            account: account,
                            plan: CodexAccountDisplay.plan(for: account, quotaPlan: quota.planType),
                            email: CodexAccountDisplay.email(for: account),
                            quota: quota,
                            status: switchStatus(for: account),
                            isSwitching: appCoordinator.isSwitching
                        ) {
                            appCoordinator.switchToAccount(account)
                        }

                        if index < accountStore.accounts.count - 1 {
                            Divider()
                                .padding(.leading, 44)
                        }
                    }
                }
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
        if let error = appCoordinator.lastError {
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
                SwiftUI.Label(refreshButtonTitle, systemImage: isRefreshingAnyQuota ? "hourglass" : "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .disabled(isRefreshingAnyQuota)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var isRefreshingAnyQuota: Bool {
        appCoordinator.isRefreshingQuota || appCoordinator.isRefreshingAccountQuotas
    }

    private var refreshButtonTitle: String {
        if isRefreshingAnyQuota {
            return "Refreshing"
        }

        return quotaRefreshSettingsStore.configuration.manualScope.refreshButtonTitle
    }

    private var lastUpdatedText: String {
        guard let latest = quotaStore.snapshot.lastRefreshDate else {
            return "Not updated"
        }

        return "Updated \(latest.formatted(date: .omitted, time: .standard))"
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
        case .ready:
            return "circle.fill"
        case .needsRefresh:
            return "clock.arrow.circlepath"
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
            return .green
        case .ready:
            return .secondary
        case .needsRefresh:
            return .orange
        case .refreshFailed:
            return .red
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

    var actionTitle: String {
        switch self {
        case .refreshFailed:
            return "Retry"
        default:
            return "Switch"
        }
    }
}

private struct PlanBadge: View {
    let plan: CodexPlan

    var body: some View {
        Text(plan.displayName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.13), in: Capsule())
            .overlay(Capsule().stroke(color.opacity(0.28), lineWidth: 0.8))
            .lineLimit(1)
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

private struct IdentityGlyph: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(color.opacity(0.12), in: Circle())
    }
}

private struct QuotaSummaryCard: View {
    let snapshot: CodexQuotaSnapshot

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 0) {
                QuotaSummaryTile(meter: snapshot.fiveHourMeter, systemImage: "timer")

                Divider()
                    .padding(.horizontal, 12)
                    .frame(height: 74)

                QuotaSummaryTile(meter: snapshot.weeklyMeter, systemImage: "calendar")
            }

            Divider()

            QuotaResetSummary(snapshot: snapshot.resetCredits)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.secondary.opacity(0.10), lineWidth: 0.8)
        )
    }
}

private struct QuotaSummaryTile: View {
    let meter: CodexQuotaMeterSnapshot
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 22, height: 22)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                Text(meter.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(valueText)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(valueSuffix)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 4) {
                ProgressBar(percent: meter.remainingPercent)
                Text(resetText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(helpText)
    }

    private var color: Color {
        QuotaTone.color(for: meter.remainingPercent)
    }

    private var valueText: String {
        guard let remainingPercent = meter.remainingPercent else {
            return compactStatus(meter.statusText)
        }

        return "\(remainingPercent)%"
    }

    private var valueSuffix: String {
        meter.remainingPercent == nil ? "" : "left"
    }

    private var resetText: String {
        guard let resetDate = meter.resetDate else {
            return meter.remainingPercent == nil ? meter.statusText : "Reset pending"
        }

        return "resets in \(RelativeTimeFormatter.shortDuration(until: resetDate))"
    }

    private var helpText: String {
        guard let resetDate = meter.resetDate else {
            return "\(meter.title): \(valueText)"
        }

        return "\(meter.title): \(valueText) left, resets \(resetDate.formatted(date: .omitted, time: .standard))"
    }

    private func compactStatus(_ text: String) -> String {
        switch text {
        case "Sign in to load", "Not loaded":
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
        HStack(spacing: 9) {
            Image(systemName: "arrow.counterclockwise.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.secondary)
                .frame(width: 22, height: 22)
                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

            Text("Reset credits")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(valueText)
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)

                if let expiryText {
                    Text(expiryText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var valueText: String {
        snapshot.availableCount.map { "\($0) available" } ?? snapshot.statusText
    }

    private var expiryText: String? {
        snapshot.nextExpiryDate.map { "expires in \(RelativeTimeFormatter.shortDuration(until: $0))" }
    }
}

private struct SectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        SwiftUI.Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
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
            return .yellow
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
    let onSwitch: () -> Void

    var body: some View {
        HStack(spacing: 7) {
            Rectangle()
                .fill(isActive ? Color.accentColor : Color.clear)
                .frame(width: 3)
                .clipShape(Capsule())

            Image(systemName: status.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(status.color)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(email)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(account.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                HStack(spacing: 6) {
                    Text(status.title)
                        .font(.caption)
                        .foregroundStyle(status.color)
                        .lineLimit(1)

                    PlanBadge(plan: plan)
                        .scaleEffect(0.82)
                        .fixedSize()

                    if let updatedText {
                        Text(updatedText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                AccountMiniMeter(title: "5H", meter: quota.fiveHourMeter)
                AccountMiniMeter(title: "W", meter: quota.weeklyMeter)
            }
            .frame(width: 96, alignment: .trailing)

            Button(status.actionTitle) {
                onSwitch()
            }
            .controlSize(.small)
            .disabled(!status.isSwitchable || isSwitching)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(rowBackground)
    }

    private var rowBackground: Color {
        if case .active = status {
            return Color.accentColor.opacity(0.06)
        }
        return Color.clear
    }

    private var updatedText: String? {
        quota.lastRefreshDate.map { "Updated \($0.formatted(date: .omitted, time: .shortened))" }
    }

    private var isActive: Bool {
        if case .active = status {
            return true
        }
        return false
    }
}

private struct AccountMiniMeter: View {
    let title: String
    let meter: CodexQuotaMeterSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(valueText)
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)
            }

            ProgressBar(percent: meter.remainingPercent)
        }
        .frame(width: 45)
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
        case "Sign in to load", "Not loaded":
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
            .frame(maxWidth: .infinity, alignment: .leading)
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
