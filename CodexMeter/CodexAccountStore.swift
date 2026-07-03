import Combine
import Foundation

@MainActor
final class CodexAccountStore: ObservableObject {
    @Published private(set) var document = CodexAccountsDocument()
    @Published private(set) var loadError: String?

    let accountsFileURL: URL
    private let fileManager: FileManager

    init() {
        self.accountsFileURL = AppStoragePaths.accountsFileURL
        self.fileManager = .default
        reload()
    }

    init(accountsFileURL: URL, fileManager: FileManager) {
        self.accountsFileURL = accountsFileURL
        self.fileManager = fileManager
        reload()
    }

    var accounts: [CodexAccount] {
        document.accounts
    }

    var activeAccount: CodexAccount? {
        guard let activeAccountId = document.activeAccountId else {
            return nil
        }
        return document.accounts.first { $0.id == activeAccountId }
    }

    func reload() {
        do {
            try ensureStorageDirectory()

            guard fileManager.fileExists(atPath: accountsFileURL.path) else {
                document = CodexAccountsDocument()
                loadError = nil
                return
            }

            let data = try Data(contentsOf: accountsFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            document = try decoder.decode(CodexAccountsDocument.self, from: data)
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    @discardableResult
    func addAccount(auth: JSONValue, preferredLabel: String?) throws -> CodexAccount {
        let fingerprint = try CodexMetadata.fingerprint(for: auth)
        let incoming = try CodexMetadata.makeAccount(auth: auth, preferredLabel: preferredLabel)
        let existingIndex = document.accounts.firstIndex { account in
            account.authFingerprint == fingerprint
                || account.id == incoming.id
                || (incoming.accountId != nil && account.accountId == incoming.accountId)
                || (incoming.accountId == nil && account.accountId == nil && account.email != nil && account.email == incoming.email)
        }
        let existing = existingIndex.map { document.accounts[$0] }
        var account = try CodexMetadata.makeAccount(auth: auth, preferredLabel: preferredLabel, existing: existing)

        if let existingIndex {
            account.lastUsedAt = Date()
            document.accounts[existingIndex] = account
        } else {
            document.accounts.append(account)
        }

        if document.activeAccountId == nil {
            document.activeAccountId = account.id
        }

        try save()
        return account
    }

    func markActive(_ accountID: String) throws {
        guard let index = document.accounts.firstIndex(where: { $0.id == accountID }) else {
            throw CodexMeterError.accountNotFound
        }

        document.activeAccountId = accountID
        document.accounts[index].lastUsedAt = Date()
        try save()
    }

    func updateLabel(accountID: String, label: String) throws {
        guard let index = document.accounts.firstIndex(where: { $0.id == accountID }) else {
            throw CodexMeterError.accountNotFound
        }

        document.accounts[index].label = label
        try save()
    }

    @discardableResult
    func updateAuth(accountID: String, auth: JSONValue) throws -> CodexAccount {
        guard let index = document.accounts.firstIndex(where: { $0.id == accountID }) else {
            throw CodexMeterError.accountNotFound
        }

        let existing = document.accounts[index]
        var updated = try CodexMetadata.makeAccount(auth: auth, preferredLabel: existing.label, existing: existing)
        updated.id = existing.id
        updated.email = updated.email ?? existing.email
        updated.accountId = updated.accountId ?? existing.accountId
        updated.lastUsedAt = Date()
        document.accounts[index] = updated
        try save()
        return updated
    }

    func removeAccount(id: String) throws {
        document.accounts.removeAll { $0.id == id }

        if document.activeAccountId == id {
            document.activeAccountId = document.accounts.first?.id
        }

        try save()
    }

    private func save() throws {
        try ensureStorageDirectory()

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(document)
        try data.write(to: accountsFileURL, options: [.atomic])
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: accountsFileURL.path)
    }

    private func ensureStorageDirectory() throws {
        let directory = accountsFileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
    }
}
