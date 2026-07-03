import AppKit
import Combine
import Foundation

@MainActor
final class AppCoordinator: ObservableObject {
    @Published private(set) var accountStore: CodexAccountStore
    @Published private(set) var usageStore: CodexUsageStore
    @Published private(set) var quotaStore: CodexQuotaStore
    @Published private(set) var menuBarDisplayStore: MenuBarDisplayStore
    @Published private(set) var launchAtLoginController: LaunchAtLoginController
    @Published var isLoggingIn = false
    @Published var isSwitching = false
    @Published var isRefreshingToken = false
    @Published var isRefreshingQuota = false
    @Published var lastMessage: String?
    @Published var lastError: String?
    @Published private(set) var tokenRefreshFailures: [String: String] = [:]

    let authWriter: CodexAuthWriter
    private static let quotaRefreshIntervalNanoseconds: UInt64 = 60 * 1_000_000_000
    private let loginService: CodexOAuthLoginService
    private let quotaService: CodexQuotaService
    private var quotaRefreshTask: Task<Void, Never>?

    init() {
        self.accountStore = CodexAccountStore()
        self.usageStore = CodexUsageStore()
        self.quotaStore = CodexQuotaStore()
        self.menuBarDisplayStore = MenuBarDisplayStore()
        self.launchAtLoginController = LaunchAtLoginController()
        self.authWriter = CodexAuthWriter()
        self.loginService = CodexOAuthLoginService()
        self.quotaService = CodexQuotaService()
    }

    init(
        accountStore: CodexAccountStore,
        usageStore: CodexUsageStore,
        quotaStore: CodexQuotaStore,
        menuBarDisplayStore: MenuBarDisplayStore? = nil,
        launchAtLoginController: LaunchAtLoginController,
        authWriter: CodexAuthWriter,
        loginService: CodexOAuthLoginService,
        quotaService: CodexQuotaService = CodexQuotaService()
    ) {
        self.accountStore = accountStore
        self.usageStore = usageStore
        self.quotaStore = quotaStore
        self.menuBarDisplayStore = menuBarDisplayStore ?? MenuBarDisplayStore()
        self.launchAtLoginController = launchAtLoginController
        self.authWriter = authWriter
        self.loginService = loginService
        self.quotaService = quotaService
    }

    func start() {
        refreshLocalState()
        refreshQuotaState()
        startQuotaRefreshLoop()
    }

    deinit {
        quotaRefreshTask?.cancel()
    }

    func refreshLocalState() {
        accountStore.reload()
        syncCurrentCodexAuth()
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
            syncCurrentCodexAuth()
            usageStore.refresh()

            var checkedAccountCount = 0
            var refreshedAccountCount = 0
            var failedAccounts: [String] = []

            for account in accountStore.accounts where account.kind == .chatgptOAuth {
                checkedAccountCount += 1

                do {
                    let result = try await refreshAccountToken(account, mode: .ifNeeded)
                    tokenRefreshFailures[account.id] = nil
                    if result.didRefresh {
                        refreshedAccountCount += 1
                    }
                } catch {
                    let message = error.localizedDescription
                    tokenRefreshFailures[account.id] = message
                    failedAccounts.append("\(account.displayName): \(message)")
                }
            }

            launchAtLoginController.refresh()
            authWriter.refreshRuntimeState()

            var quotaFetchError: Error?
            do {
                try await refreshActiveQuota()
            } catch {
                quotaFetchError = error
                quotaStore.applyError(error.localizedDescription, activeAccount: accountStore.activeAccount)
            }

            if failedAccounts.isEmpty && quotaFetchError == nil {
                lastError = nil
                lastMessage = checkedAccountCount == 0
                    ? "Local state refreshed."
                    : "Checked \(checkedAccountCount) account(s); refreshed \(refreshedAccountCount)."
            } else {
                let tokenMessage = failedAccounts.isEmpty
                    ? nil
                    : "Token refresh failed for \(failedAccounts.count) account(s): \(failedAccounts.prefix(2).joined(separator: "; "))"
                let quotaMessage = quotaFetchError.map { "Quota unavailable: \($0.localizedDescription)" }
                lastError = [tokenMessage, quotaMessage].compactMap(\.self).joined(separator: " ")
                lastMessage = nil
            }
        }
    }

    private func startQuotaRefreshLoop() {
        guard quotaRefreshTask == nil else {
            return
        }

        quotaRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: Self.quotaRefreshIntervalNanoseconds)
                } catch {
                    return
                }

                guard !Task.isCancelled else {
                    return
                }

                let didRefresh = await MainActor.run { [weak self] in
                    guard let self else {
                        return false
                    }

                    self.refreshQuotaState()
                    return true
                }

                guard didRefresh else {
                    return
                }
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
                tokenRefreshFailures[preparedAccount.id] = nil
                try authWriter.write(auth: preparedAccount.auth)
                try accountStore.markActive(preparedAccount.id)
                lastMessage = "Switched to \(preparedAccount.displayName). Restart Codex to make it take effect."
            } catch {
                tokenRefreshFailures[account.id] = error.localizedDescription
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
            tokenRefreshFailures[account.id] = nil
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

    func tokenRefreshFailure(for accountID: String) -> String? {
        tokenRefreshFailures[accountID]
    }

    private func refreshActiveQuota() async throws {
        guard let account = accountStore.activeAccount else {
            quotaStore.apply(quota: nil, resetCredits: nil, activeAccount: nil)
            return
        }

        guard account.kind == .chatgptOAuth else {
            quotaStore.applyError("API key accounts do not expose ChatGPT quota.", activeAccount: account)
            return
        }

        do {
            let quota = try await quotaService.fetchQuota(auth: account.auth)
            let resetCredits = try? await quotaService.fetchResetCredits(auth: account.auth)
            quotaStore.apply(quota: quota, resetCredits: resetCredits, activeAccount: account)
        } catch let error as CodexQuotaServiceError where error.isUnauthorized {
            let refreshedAccount = try await refreshAccountToken(account, mode: .force).account
            let quota = try await quotaService.fetchQuota(auth: refreshedAccount.auth)
            let resetCredits = try? await quotaService.fetchResetCredits(auth: refreshedAccount.auth)
            quotaStore.apply(quota: quota, resetCredits: resetCredits, activeAccount: refreshedAccount)
        }
    }

    @discardableResult
    private func syncCurrentCodexAuth() -> CodexAccount? {
        do {
            let auth = try authWriter.readCurrentAuth()
            let account = try accountStore.addAccount(auth: auth, preferredLabel: nil)
            try accountStore.markActive(account.id)
            tokenRefreshFailures[account.id] = nil
            return account
        } catch CodexMeterError.missingCodexAuth {
            return nil
        } catch {
            lastError = "Could not read ~/.codex/auth.json: \(error.localizedDescription)"
            return nil
        }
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
        tokenRefreshFailures[updatedAccount.id] = nil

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
