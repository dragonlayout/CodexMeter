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

        do {
            try authWriter.write(auth: account.auth)
            try accountStore.markActive(account.id)
            lastMessage = "Switched to \(account.displayName). Restart Codex to make it take effect."
        } catch {
            lastError = error.localizedDescription
            lastMessage = nil
        }

        isSwitching = false
        refreshLocalState()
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

        isRefreshingToken = true
        lastError = nil
        lastMessage = "Refreshing token..."

        Task {
            do {
                let refreshedAuth = try await loginService.refresh(auth: account.auth)
                let updatedAccount = try accountStore.updateAuth(accountID: account.id, auth: refreshedAuth)

                if accountStore.document.activeAccountId == updatedAccount.id {
                    try authWriter.write(auth: refreshedAuth)
                }

                lastMessage = "Refreshed \(updatedAccount.displayName). Restart Codex if it is running."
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
}
