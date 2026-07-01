import Foundation

enum CodexAccountKind: String, Codable {
    case chatgptOAuth = "chatgpt_oauth"
    case apiKey = "api_key"
    case unknown
}

struct CodexAccountsDocument: Codable, Equatable {
    var version = 1
    var activeAccountId: String?
    var accounts: [CodexAccount] = []
}

struct CodexAccount: Identifiable, Codable, Equatable {
    var id: String
    var label: String
    var email: String?
    var accountId: String?
    var kind: CodexAccountKind
    var createdAt: Date
    var lastUsedAt: Date?
    var authFingerprint: String
    var auth: JSONValue

    var displayName: String {
        if !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return label
        }
        return email ?? accountId ?? "Codex Account"
    }

    var subtitle: String {
        switch (email, accountId) {
        case (.some(let email), .some(let accountId)):
            return "\(email) · \(accountId)"
        case (.some(let email), .none):
            return email
        case (.none, .some(let accountId)):
            return accountId
        case (.none, .none):
            return kind.rawValue
        }
    }
}
