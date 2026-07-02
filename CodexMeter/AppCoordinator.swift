import AppKit
import Combine
import Foundation

@MainActor
final class AppCoordinator: ObservableObject {
    @Published private(set) var accountStore: CodexAccountStore
    @Published private(set) var usageStore: CodexUsageStore
    @Published private(set) var quotaStore: CodexQuotaStore
    @Published private(set) var launchAtLoginController: LaunchAtLoginController
    @Published var isLoggingIn = false
    @Published var isSwitching = false
    @Published var isRefreshingToken = false
    @Published var isRefreshingQuota = false
    @Published var lastMessage: String?
    @Published var lastError: String?

    let authWriter: CodexAuthWriter
    private let loginService: CodexOAuthLoginService

    init() {
        self.accountStore = CodexAccountStore()
        self.usageStore = CodexUsageStore()
        self.quotaStore = CodexQuotaStore()
        self.launchAtLoginController = LaunchAtLoginController()
        self.authWriter = CodexAuthWriter()
        self.loginService = CodexOAuthLoginService()
    }

    init(
        accountStore: CodexAccountStore,
        usageStore: CodexUsageStore,
        quotaStore: CodexQuotaStore,
        launchAtLoginController: LaunchAtLoginController,
        authWriter: CodexAuthWriter,
        loginService: CodexOAuthLoginService
    ) {
        self.accountStore = accountStore
        self.usageStore = usageStore
        self.quotaStore = quotaStore
        self.launchAtLoginController = launchAtLoginController
        self.authWriter = authWriter
        self.loginService = loginService
    }

    func start() {
        refreshLocalState()
    }

    func refreshLocalState() {
        accountStore.reload()
        usageStore.refresh()
        quotaStore.refreshPlaceholder(activeAccount: accountStore.activeAccount)
        launchAtLoginController.refresh()
        authWriter.refreshRuntimeState()
    }

    func refreshQuotaState() {
        guard !isRefreshingQuota else {
            return
        }

        isRefreshingQuota = true
        lastError = nil
        lastMessage = "Refreshing quota state..."

        Task {
            defer {
                isRefreshingQuota = false
            }

            accountStore.reload()
            usageStore.refresh()

            var checkedAccountCount = 0
            var refreshedAccountCount = 0
            var failedAccounts: [String] = []

            for account in accountStore.accounts where account.kind == .chatgptOAuth {
                checkedAccountCount += 1

                do {
                    let result = try await refreshAccountToken(account, mode: .ifNeeded)
                    if result.didRefresh {
                        refreshedAccountCount += 1
                    }
                } catch {
                    failedAccounts.append("\(account.displayName): \(error.localizedDescription)")
                }
            }

            launchAtLoginController.refresh()
            authWriter.refreshRuntimeState()
            quotaStore.refreshPlaceholder(
                activeAccount: accountStore.activeAccount,
                checkedAccountCount: checkedAccountCount,
                refreshedAccountCount: refreshedAccountCount,
                failedAccountCount: failedAccounts.count
            )

            if failedAccounts.isEmpty {
                lastError = nil
                lastMessage = checkedAccountCount == 0
                    ? "Local state refreshed."
                    : "Checked \(checkedAccountCount) account(s); refreshed \(refreshedAccountCount)."
            } else {
                lastError = "Token refresh failed for \(failedAccounts.count) account(s): \(failedAccounts.prefix(2).joined(separator: "; "))"
                lastMessage = nil
            }
        }
    }

    func addAccountWithOAuth() {
        guard !isLoggingIn else {
            return
        }

        isLoggingIn = true
        lastError = nil
        lastMessage = "Opening Codex login..."

        Task {
            do {
                let auth = try await loginService.login()
                let account = try accountStore.addAccount(auth: auth, preferredLabel: nil)
                try authWriter.write(auth: auth)
                try accountStore.markActive(account.id)
                quotaStore.refreshPlaceholder(activeAccount: accountStore.activeAccount)
                lastMessage = "Signed in as \(account.displayName). Restart Codex to use this account."
            } catch {
                lastError = error.localizedDescription
                lastMessage = nil
            }

            isLoggingIn = false
            refreshLocalState()
        }
    }

    func importCurrentCodexAuth() {
        do {
            let auth = try authWriter.readCurrentAuth()
            let account = try accountStore.addAccount(auth: auth, preferredLabel: "Imported")
            try accountStore.markActive(account.id)
            lastMessage = "Imported \(account.displayName)."
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            lastMessage = nil
        }

        refreshLocalState()
    }

    func switchToAccount(_ account: CodexAccount) {
        guard !isSwitching else {
            return
        }

        isSwitching = true
        lastError = nil
        lastMessage = "Switching account..."

        Task {
            do {
                let latestAccount = accountStore.accounts.first { $0.id == account.id } ?? account
                let preparedAccount = try await refreshAccountToken(latestAccount, mode: .ifNeeded).account
                try authWriter.write(auth: preparedAccount.auth)
                try accountStore.markActive(preparedAccount.id)
                lastMessage = "Switched to \(preparedAccount.displayName). Restart Codex to make it take effect."
            } catch {
                lastError = error.localizedDescription
                lastMessage = nil
            }

            isSwitching = false
            refreshLocalState()
        }
    }

    func refreshActiveToken() {
        guard !isRefreshingToken else {
            return
        }

        guard let account = accountStore.activeAccount else {
            lastError = "No active account."
            lastMessage = nil
            return
        }

        guard account.kind == .chatgptOAuth else {
            lastError = "Only ChatGPT OAuth accounts can refresh tokens."
            lastMessage = nil
            return
        }

        isRefreshingToken = true
        lastError = nil
        lastMessage = "Refreshing token..."

        Task {
            do {
                let result = try await refreshAccountToken(account, mode: .force)
                lastMessage = "Refreshed \(result.account.displayName). Restart Codex if it is running."
                lastError = nil
            } catch {
                lastError = error.localizedDescription
                lastMessage = nil
            }

            isRefreshingToken = false
            refreshLocalState()
        }
    }

    func removeAccount(_ account: CodexAccount) {
        do {
            try accountStore.removeAccount(id: account.id)
            lastMessage = "Removed \(account.displayName)."
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            lastMessage = nil
        }

        refreshLocalState()
    }

    func revealAccountsFile() {
        NSWorkspace.shared.activateFileViewerSelecting([accountStore.accountsFileURL])
    }

    func revealCodexAuthFile() {
        NSWorkspace.shared.activateFileViewerSelecting([authWriter.authFileURL])
    }

    @discardableResult
    private func refreshAccountToken(
        _ account: CodexAccount,
        mode: TokenRefreshMode
    ) async throws -> TokenRefreshResult {
        guard account.kind == .chatgptOAuth else {
            return TokenRefreshResult(account: account, didRefresh: false, reason: nil)
        }

        let tokenState = CodexTokenState.evaluate(auth: account.auth)

        if mode == .ifNeeded && !tokenState.needsRefresh {
            return TokenRefreshResult(account: account, didRefresh: false, reason: nil)
        }

        let refreshedAuth = try await loginService.refresh(auth: account.auth)
        let updatedAccount = try accountStore.updateAuth(accountID: account.id, auth: refreshedAuth)

        if accountStore.document.activeAccountId == updatedAccount.id {
            try authWriter.write(auth: refreshedAuth)
        }

        return TokenRefreshResult(
            account: updatedAccount,
            didRefresh: true,
            reason: tokenState.refreshReason
        )
    }
}

private enum TokenRefreshMode {
    case force
    case ifNeeded
}

private struct TokenRefreshResult {
    let account: CodexAccount
    let didRefresh: Bool
    let reason: CodexTokenRefreshReason?
}
