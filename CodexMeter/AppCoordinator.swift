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
    @Published private(set) var quotaRefreshSettingsStore: QuotaRefreshSettingsStore
    @Published var isLoggingIn = false
    @Published var isSwitching = false
    @Published private(set) var switchingAccountID: String?
    @Published var isRefreshingQuota = false
    @Published var isRefreshingAccountQuotas = false
    @Published var lastMessage: String?
    @Published var lastError: String?
    @Published private(set) var tokenRefreshFailures: [String: String] = [:]
    @Published private(set) var accountsRequiringSignIn: Set<String> = []

    let authWriter: CodexAuthWriter
    private let loginService: CodexOAuthLoginService
    private let quotaService: CodexQuotaService
    private var quotaRefreshTask: Task<Void, Never>?
    private var quotaRefreshSettingsCancellable: AnyCancellable?

    init() {
        self.accountStore = CodexAccountStore()
        self.usageStore = CodexUsageStore()
        self.quotaStore = CodexQuotaStore()
        self.menuBarDisplayStore = MenuBarDisplayStore()
        self.launchAtLoginController = LaunchAtLoginController()
        self.quotaRefreshSettingsStore = QuotaRefreshSettingsStore()
        self.authWriter = CodexAuthWriter()
        self.loginService = CodexOAuthLoginService()
        self.quotaService = CodexQuotaService()
        observeQuotaRefreshSettings()
    }

    init(
        accountStore: CodexAccountStore,
        usageStore: CodexUsageStore,
        quotaStore: CodexQuotaStore,
        menuBarDisplayStore: MenuBarDisplayStore? = nil,
        launchAtLoginController: LaunchAtLoginController,
        quotaRefreshSettingsStore: QuotaRefreshSettingsStore? = nil,
        authWriter: CodexAuthWriter,
        loginService: CodexOAuthLoginService,
        quotaService: CodexQuotaService = CodexQuotaService()
    ) {
        self.accountStore = accountStore
        self.usageStore = usageStore
        self.quotaStore = quotaStore
        self.menuBarDisplayStore = menuBarDisplayStore ?? MenuBarDisplayStore()
        self.launchAtLoginController = launchAtLoginController
        self.quotaRefreshSettingsStore = quotaRefreshSettingsStore ?? QuotaRefreshSettingsStore()
        self.authWriter = authWriter
        self.loginService = loginService
        self.quotaService = quotaService
        observeQuotaRefreshSettings()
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
        quotaStore.refreshPlaceholder(activeAccount: accountStore.activeAccount)
        launchAtLoginController.refresh()
        authWriter.refreshRuntimeState()
    }

    func refreshQuotaState() {
        refreshAccountQuotaState(scope: accountQuotaRefreshScope(from: quotaRefreshSettingsStore.configuration.manualScope))
    }

    func refreshCurrentQuotaState() {
        refreshAccountQuotaState(scope: .activeAccount)
    }

    func refreshAllAccountQuotaState() {
        refreshAccountQuotaState(scope: .allAccounts)
    }

    private func observeQuotaRefreshSettings() {
        quotaRefreshSettingsCancellable = quotaRefreshSettingsStore.$configuration
            .map { configuration in
                QuotaAutoRefreshConfiguration(
                    scope: configuration.autoRefreshScope,
                    interval: configuration.autoRefreshInterval
                )
            }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.restartQuotaRefreshLoop()
                }
            }
    }

    private func startQuotaRefreshLoop() {
        restartQuotaRefreshLoop()
    }

    private func restartQuotaRefreshLoop() {
        quotaRefreshTask?.cancel()
        quotaRefreshTask = nil

        guard let interval = quotaRefreshSettingsStore.configuration.autoRefreshInterval.nanoseconds else {
            return
        }

        quotaRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: interval)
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

                    let scope = self.accountQuotaRefreshScope(from: self.quotaRefreshSettingsStore.configuration.autoRefreshScope)
                    self.refreshAccountQuotaState(scope: scope)
                    return true
                }

                guard didRefresh else {
                    return
                }
            }
        }
    }

    private func accountQuotaRefreshScope(from scope: QuotaRefreshAccountScope) -> AccountQuotaRefreshScope {
        switch scope {
        case .activeAccount:
            return .activeAccount
        case .allAccounts:
            return .allAccounts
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
                clearTokenRefreshFailure(for: account.id)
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
            clearTokenRefreshFailure(for: account.id)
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
        switchingAccountID = account.id
        lastError = nil
        lastMessage = "Switching account..."

        Task {
            do {
                let latestAccount = accountStore.accounts.first { $0.id == account.id } ?? account
                let preparedAccount: CodexAccount

                do {
                    preparedAccount = try await refreshAccountToken(latestAccount, mode: .ifNeeded).account
                } catch {
                    markTokenRefreshFailure(for: account.id, error: error)
                    throw error
                }

                clearTokenRefreshFailure(for: preparedAccount.id)
                try authWriter.write(auth: preparedAccount.auth)
                try accountStore.markActive(preparedAccount.id)
                lastMessage = "Switched to \(preparedAccount.displayName). Restart Codex to make it take effect."
            } catch {
                lastError = error.localizedDescription
                lastMessage = nil
            }

            isSwitching = false
            switchingAccountID = nil
            refreshLocalState()
        }
    }

    func removeAccount(_ account: CodexAccount) {
        do {
            try accountStore.removeAccount(id: account.id)
            clearTokenRefreshFailure(for: account.id)
            quotaStore.removeAccountSnapshot(id: account.id)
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

    func accountNeedsSignIn(for accountID: String) -> Bool {
        accountsRequiringSignIn.contains(accountID)
    }

    private func refreshAccountQuotaState(
        scope: AccountQuotaRefreshScope,
        tokenMode: TokenRefreshMode = .ifNeeded
    ) {
        guard !isRefreshingQuota && !isRefreshingAccountQuotas else {
            return
        }

        let refreshesActiveAccount = scope.refreshesActiveAccount
        let refreshesAccountList = scope.refreshesAccountList

        if refreshesActiveAccount {
            isRefreshingQuota = true
        }
        if refreshesAccountList {
            isRefreshingAccountQuotas = true
        }

        lastError = nil
        lastMessage = nil

        Task {
            defer {
                if refreshesActiveAccount {
                    isRefreshingQuota = false
                }
                if refreshesAccountList {
                    isRefreshingAccountQuotas = false
                }
            }

            prepareForQuotaRefresh()
            let result = await refreshAccountQuotasAfterPreparation(scope: scope, tokenMode: tokenMode)
            applyRefreshResult(currentError: result.currentError, accountErrors: result.accountErrors)
        }
    }

    private func prepareForQuotaRefresh() {
        accountStore.reload()
        syncCurrentCodexAuth()
        quotaStore.refreshPlaceholder(activeAccount: accountStore.activeAccount)
        launchAtLoginController.refresh()
        authWriter.refreshRuntimeState()
    }

    private func refreshAccountQuotasAfterPreparation(
        scope: AccountQuotaRefreshScope,
        tokenMode: TokenRefreshMode
    ) async -> AccountQuotaRefreshResult {
        var currentError: Error?
        var accountErrors: [String] = []

        if scope.refreshesActiveAccount {
            currentError = await refreshCurrentQuotaAfterPreparation(tokenMode: tokenMode)
        }

        if scope.refreshesAccountList {
            accountErrors = await refreshAccountListQuotasAfterPreparation(
                skipActiveAccount: scope.refreshesActiveAccount,
                tokenMode: tokenMode
            )
        }

        return AccountQuotaRefreshResult(currentError: currentError, accountErrors: accountErrors)
    }

    private func refreshCurrentQuotaAfterPreparation(tokenMode: TokenRefreshMode) async -> Error? {
        guard let account = accountStore.activeAccount else {
            quotaStore.apply(quota: nil, resetCredits: nil, activeAccount: nil)
            return nil
        }

        guard account.kind == .chatgptOAuth else {
            quotaStore.applyError("Not supported", activeAccount: account)
            return nil
        }

        do {
            let result = try await fetchQuota(for: account, includeResetCredits: true, tokenMode: tokenMode)
            clearTokenRefreshFailure(for: result.account.id)
            quotaStore.apply(
                quota: result.quota,
                resetCredits: result.resetCredits,
                activeAccount: result.account
            )
            return nil
        } catch {
            quotaStore.applyError(quotaRefreshErrorMessage(for: account.id, error: error), activeAccount: account)
            return error
        }
    }

    private func refreshAccountListQuotasAfterPreparation(
        skipActiveAccount: Bool,
        tokenMode: TokenRefreshMode
    ) async -> [String] {
        var failures: [String] = []
        let activeAccountID = skipActiveAccount ? accountStore.document.activeAccountId : nil

        for account in accountStore.accounts {
            if account.id == activeAccountID {
                continue
            }

            guard account.kind == .chatgptOAuth else {
                quotaStore.applyAccountError("Not supported", account: account)
                continue
            }

            do {
                let result = try await fetchQuota(for: account, includeResetCredits: true, tokenMode: tokenMode)
                clearTokenRefreshFailure(for: result.account.id)
                quotaStore.applyAccountQuota(
                    result.quota,
                    resetCredits: result.resetCredits,
                    account: result.account
                )
            } catch {
                let message = quotaRefreshErrorMessage(for: account.id, error: error)
                quotaStore.applyAccountError(message, account: account)
                failures.append("\(account.displayName): \(message)")
            }
        }

        return failures
    }

    private func applyRefreshResult(currentError: Error?, accountErrors: [String]) {
        if let currentError {
            lastError = currentError.localizedDescription
            lastMessage = nil
            return
        }

        if !accountErrors.isEmpty {
            lastError = "Some accounts could not refresh: \(accountErrors.prefix(2).joined(separator: "; "))"
            lastMessage = nil
            return
        }

        lastError = nil
        lastMessage = nil
    }

    private func fetchQuota(
        for account: CodexAccount,
        includeResetCredits: Bool,
        tokenMode: TokenRefreshMode
    ) async throws -> QuotaFetchResult {
        let preparedAccount: CodexAccount

        do {
            preparedAccount = try await refreshAccountToken(account, mode: tokenMode).account
        } catch {
            markTokenRefreshFailure(for: account.id, error: error)
            throw error
        }

        do {
            return try await fetchQuotaWithCurrentAccessToken(
                for: preparedAccount,
                includeResetCredits: includeResetCredits
            )
        } catch let error as CodexQuotaServiceError where error.isUnauthorized && tokenMode != .force {
            let refreshedAccount: CodexAccount

            do {
                refreshedAccount = try await refreshAccountToken(preparedAccount, mode: .force).account
            } catch {
                markTokenRefreshFailure(for: preparedAccount.id, error: error)
                throw error
            }

            return try await fetchQuotaWithCurrentAccessToken(
                for: refreshedAccount,
                includeResetCredits: includeResetCredits
            )
        }
    }

    private func fetchQuotaWithCurrentAccessToken(
        for account: CodexAccount,
        includeResetCredits: Bool
    ) async throws -> QuotaFetchResult {
        let quota = try await quotaService.fetchQuota(auth: account.auth)
        let resetCredits: CodexRemoteResetCreditsSnapshot?

        if includeResetCredits {
            resetCredits = try? await quotaService.fetchResetCredits(auth: account.auth)
        } else {
            resetCredits = nil
        }

        return QuotaFetchResult(
            account: account,
            quota: quota,
            resetCredits: resetCredits
        )
    }

    @discardableResult
    private func syncCurrentCodexAuth() -> CodexAccount? {
        do {
            let auth = try authWriter.readCurrentAuth()
            let account = try accountStore.addAccount(auth: auth, preferredLabel: nil)
            try accountStore.markActive(account.id)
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
        clearTokenRefreshFailure(for: updatedAccount.id)

        if accountStore.document.activeAccountId == updatedAccount.id {
            try authWriter.write(auth: refreshedAuth)
        }

        return TokenRefreshResult(
            account: updatedAccount,
            didRefresh: true,
            reason: tokenState.refreshReason
        )
    }

    private func clearTokenRefreshFailure(for accountID: String) {
        var failures = tokenRefreshFailures
        failures[accountID] = nil
        tokenRefreshFailures = failures

        var signInRequired = accountsRequiringSignIn
        signInRequired.remove(accountID)
        accountsRequiringSignIn = signInRequired
    }

    private func markTokenRefreshFailure(for accountID: String, error: Error) {
        let requiresSignIn = tokenRefreshFailureRequiresSignIn(error)
        let message = requiresSignIn
            ? "Sign in required. \(error.localizedDescription)"
            : "Could not refresh session: \(error.localizedDescription)"

        var failures = tokenRefreshFailures
        failures[accountID] = message
        tokenRefreshFailures = failures

        var signInRequired = accountsRequiringSignIn
        if requiresSignIn {
            signInRequired.insert(accountID)
        } else {
            signInRequired.remove(accountID)
        }
        accountsRequiringSignIn = signInRequired
    }

    private func tokenRefreshFailureRequiresSignIn(_ error: Error) -> Bool {
        guard let error = error as? CodexMeterError else {
            return false
        }

        switch error {
        case .oauthMissingRefreshToken, .oauthTokenResponseInvalid:
            return true
        case .oauthTokenExchangeFailed(let detail):
            let normalized = detail.lowercased()
            return normalized.contains("invalid_grant")
                || normalized.contains("expired")
                || normalized.contains("revoked")
                || normalized.contains("invalid refresh")
                || normalized.contains("refresh token")
        default:
            return false
        }
    }

    private func quotaRefreshErrorMessage(for accountID: String, error: Error) -> String {
        if accountsRequiringSignIn.contains(accountID) {
            return "Sign in required"
        }

        return error.localizedDescription
    }
}

private enum AccountQuotaRefreshScope {
    case activeAccount
    case allAccounts

    var refreshesActiveAccount: Bool {
        switch self {
        case .activeAccount, .allAccounts:
            return true
        }
    }

    var refreshesAccountList: Bool {
        switch self {
        case .activeAccount:
            return false
        case .allAccounts:
            return true
        }
    }
}

private enum TokenRefreshMode {
    case force
    case ifNeeded
}

private struct AccountQuotaRefreshResult {
    let currentError: Error?
    let accountErrors: [String]
}

private struct QuotaAutoRefreshConfiguration: Equatable {
    let scope: QuotaRefreshAccountScope
    let interval: QuotaAutoRefreshInterval
}

private struct TokenRefreshResult {
    let account: CodexAccount
    let didRefresh: Bool
    let reason: CodexTokenRefreshReason?
}

private struct QuotaFetchResult {
    let account: CodexAccount
    let quota: CodexRemoteQuotaSnapshot
    let resetCredits: CodexRemoteResetCreditsSnapshot?
}
