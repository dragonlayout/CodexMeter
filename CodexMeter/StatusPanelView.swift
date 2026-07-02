import SwiftUI

struct StatusPanelView: View {
    @ObservedObject private var appCoordinator: AppCoordinator
    @ObservedObject private var accountStore: CodexAccountStore
    @ObservedObject private var usageStore: CodexUsageStore
    @ObservedObject private var quotaStore: CodexQuotaStore
    @ObservedObject private var authWriter: CodexAuthWriter

    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    init(
        appCoordinator: AppCoordinator,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appCoordinator = appCoordinator
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        _accountStore = ObservedObject(wrappedValue: appCoordinator.accountStore)
        _usageStore = ObservedObject(wrappedValue: appCoordinator.usageStore)
        _quotaStore = ObservedObject(wrappedValue: appCoordinator.quotaStore)
        _authWriter = ObservedObject(wrappedValue: appCoordinator.authWriter)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    accountSummary
                    quotaSummary
                    usageSummary
                    accountList
                    messageArea
                }
                .padding(16)
            }
            Divider()
            footer
        }
        .frame(width: 380, height: 520)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.accentColor)

            VStack(alignment: .leading, spacing: 1) {
                Text("CodexMeter")
                    .font(.headline)
                Text(accountStore.activeAccount?.displayName ?? "No active account")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                appCoordinator.refreshQuotaState()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .disabled(appCoordinator.isRefreshingQuota)
            .help("Refresh")

            Button {
                appCoordinator.refreshActiveToken()
            } label: {
                Image(systemName: "key.viewfinder")
            }
            .buttonStyle(.borderless)
            .disabled(accountStore.activeAccount?.kind != .chatgptOAuth || appCoordinator.isRefreshingToken)
            .help("Refresh token")

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help("Settings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var accountSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Account", systemImage: "person.crop.circle")

            if let account = accountStore.activeAccount {
                VStack(alignment: .leading, spacing: 6) {
                    Text(account.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                    Text(account.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    if authWriter.runningCodexAppCount > 0 {
                        Label("Restart Codex after switching accounts.", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                EmptyStateBlock(
                    title: "No account yet",
                    subtitle: "Start a Codex login or import an existing ~/.codex/auth.json."
                )
            }
        }
    }

    private var quotaSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Quota", systemImage: "gauge.with.dots.needle.50percent")

            VStack(spacing: 8) {
                MetricRow(title: "5H", value: quotaStore.snapshot.fiveHourWindow)
                MetricRow(title: "Weekly", value: quotaStore.snapshot.weeklyWindow)
                MetricRow(title: "Reset", value: quotaStore.snapshot.resetHint)
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var usageSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Local Usage", systemImage: "folder")

            VStack(spacing: 8) {
                MetricRow(title: "Sessions", value: "\(usageStore.summary.sessionFileCount)")
                MetricRow(title: "Archived", value: "\(usageStore.summary.archivedSessionFileCount)")
                MetricRow(title: "Storage", value: usageStore.summary.formattedSize)
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var accountList: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Switch", systemImage: "arrow.triangle.2.circlepath")

            if accountStore.accounts.isEmpty {
                EmptyStateBlock(title: "No saved accounts", subtitle: "Saved accounts will appear here.")
            } else {
                VStack(spacing: 6) {
                    ForEach(accountStore.accounts) { account in
                        AccountRow(
                            account: account,
                            isActive: account.id == accountStore.document.activeAccountId,
                            isSwitching: appCoordinator.isSwitching
                        ) {
                            appCoordinator.switchToAccount(account)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var messageArea: some View {
        if let error = appCoordinator.lastError {
            Label(error, systemImage: "xmark.octagon")
                .font(.caption)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if let message = appCoordinator.lastMessage {
            Label(message, systemImage: "checkmark.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                appCoordinator.addAccountWithOAuth()
            } label: {
                Label(appCoordinator.isLoggingIn ? "Signing in" : "Add", systemImage: "plus")
            }
            .disabled(appCoordinator.isLoggingIn)

            Button {
                appCoordinator.importCurrentCodexAuth()
            } label: {
                Label("Import", systemImage: "square.and.arrow.down")
            }

            Spacer()

            Button {
                onQuit()
            } label: {
                Image(systemName: "power")
            }
            .help("Quit")
        }
        .padding(12)
    }
}

private struct SectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }
}

private struct MetricRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
        }
        .font(.caption)
    }
}

private struct AccountRow: View {
    let account: CodexAccount
    let isActive: Bool
    let isSwitching: Bool
    let onSwitch: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "person.crop.circle")
                .foregroundStyle(isActive ? .green : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(account.displayName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(account.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                onSwitch()
            } label: {
                Image(systemName: "arrow.right.circle")
            }
            .buttonStyle(.borderless)
            .disabled(isActive || isSwitching)
            .help("Use this account")
        }
        .padding(10)
        .background(Color(nsColor: isActive ? .selectedContentBackgroundColor.withAlphaComponent(0.12) : .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

#Preview {
    StatusPanelView(appCoordinator: AppCoordinator(), onOpenSettings: {}, onQuit: {})
}
