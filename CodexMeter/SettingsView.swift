import Combine
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general = "General"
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
            appCoordinator.refreshLocalState()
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
