import CryptoKit
import Foundation

enum CodexMetadata {
    static func fingerprint(for auth: JSONValue) throws -> String {
        let data = try auth.encodedData(prettyPrinted: false)
        return sha256Hex(data)
    }

    static func makeAccount(auth: JSONValue, preferredLabel: String?, existing: CodexAccount? = nil) throws -> CodexAccount {
        let fingerprint = try fingerprint(for: auth)
        let identity = identity(for: auth)
        let kind = detectKind(auth)
        let id = identity.storageIDSeed ?? "account-\(fingerprint.prefix(16))"
        let label = preferredLabel
            ?? existing?.label
            ?? identity.name
            ?? identity.email
            ?? identity.accountID
            ?? identity.subject
            ?? "Codex Account"

        return CodexAccount(
            id: stableAccountID(from: id, fingerprint: fingerprint),
            label: label,
            email: identity.email,
            accountId: identity.accountID,
            kind: kind,
            createdAt: existing?.createdAt ?? Date(),
            lastUsedAt: existing?.lastUsedAt,
            authFingerprint: fingerprint,
            auth: auth
        )
    }

    static func matchesStoredAccount(_ account: CodexAccount, incoming: CodexAccount) -> Bool {
        if account.authFingerprint == incoming.authFingerprint {
            return true
        }

        let existingIdentity = identity(for: account.auth)
        let incomingIdentity = identity(for: incoming.auth)

        if let incomingWorkspaceKey = incomingIdentity.workspaceKey,
           incomingWorkspaceKey == existingIdentity.workspaceKey {
            return true
        }

        if incomingIdentity.userID == nil,
           existingIdentity.userID == nil,
           let incomingAccountID = incomingIdentity.accountID,
           firstNonEmpty(account.accountId) == incomingAccountID {
            return true
        }

        if account.id == incoming.id && incomingIdentity.isSpecificEnoughForIDMatch {
            return true
        }

        if incomingIdentity.canUseUserFallback,
           let incomingUserKey = incomingIdentity.userKey,
           incomingUserKey == existingIdentity.userKey {
            return true
        }

        if incoming.kind != .chatgptOAuth,
           account.kind != .chatgptOAuth,
           incoming.accountId == nil,
           account.accountId == nil,
           let email = firstNonEmpty(account.email),
           let incomingEmail = firstNonEmpty(incoming.email),
           email == incomingEmail {
            return true
        }

        return false
    }

    static func reusableAccountID(from account: CodexAccount) -> String? {
        let identity = identity(for: account.auth)
        return identity.accountID ?? OpenAIAuthClaims.sanitizedAccountID(account.accountId, subject: identity.subject)
    }

    private static func detectKind(_ auth: JSONValue) -> CodexAccountKind {
        if auth.value(at: ["tokens", "access_token"])?.stringValue != nil {
            return .chatgptOAuth
        }

        if auth.value(at: ["OPENAI_API_KEY"])?.stringValue != nil {
            return .apiKey
        }

        return .unknown
    }

    private static func identity(for auth: JSONValue) -> CodexAccountIdentity {
        let tokens = auth.value(at: ["tokens"])
        let idClaims = tokens?.value(at: ["id_token"])?.stringValue.flatMap(JWTClaims.decode)
        let accessClaims = tokens?.value(at: ["access_token"])?.stringValue.flatMap(JWTClaims.decode)
        let subject = firstNonEmpty(
            OpenAIAuthClaims.subject(from: idClaims),
            OpenAIAuthClaims.subject(from: accessClaims)
        )
        let tokenAccountID = OpenAIAuthClaims.sanitizedAccountID(
            tokens?.value(at: ["account_id"])?.stringValue,
            subject: subject
        )
        let userID = firstNonEmpty(
            OpenAIAuthClaims.userID(from: idClaims),
            OpenAIAuthClaims.userID(from: accessClaims)
        )
        let accountID = firstNonEmpty(
            tokenAccountID,
            OpenAIAuthClaims.sanitizedAccountID(OpenAIAuthClaims.accountID(from: idClaims), subject: subject),
            OpenAIAuthClaims.sanitizedAccountID(OpenAIAuthClaims.accountID(from: accessClaims), subject: subject)
        )
        let organizationID = firstNonEmpty(
            OpenAIAuthClaims.defaultOrganizationID(from: idClaims),
            OpenAIAuthClaims.defaultOrganizationID(from: accessClaims)
        )
        let planType = firstNonEmpty(
            OpenAIAuthClaims.planType(from: idClaims),
            OpenAIAuthClaims.planType(from: accessClaims),
            auth.value(at: ["auth_file_plan_type"])?.stringValue,
            auth.value(at: ["plan_type"])?.stringValue
        )

        return CodexAccountIdentity(
            accountID: accountID,
            userID: userID,
            organizationID: organizationID,
            subject: subject,
            email: firstNonEmpty(
                idClaims?["email"] as? String,
                OpenAIAuthClaims.profileString("email", from: idClaims),
                OpenAIAuthClaims.profileString("email", from: accessClaims)
            ),
            name: firstNonEmpty(
                idClaims?["name"] as? String,
                OpenAIAuthClaims.profileString("name", from: idClaims),
                OpenAIAuthClaims.profileString("name", from: accessClaims)
            ),
            planType: planType
        )
    }

    private static func stableAccountID(from value: String, fingerprint: String) -> String {
        let cleaned = value
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9._-]", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-._"))

        guard !cleaned.isEmpty else {
            return "account-\(fingerprint.prefix(16))"
        }

        return cleaned
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

private struct CodexAccountIdentity: Equatable {
    var accountID: String?
    var userID: String?
    var organizationID: String?
    var subject: String?
    var email: String?
    var name: String?
    var planType: String?

    var storageIDSeed: String? {
        if let userID, let accountID {
            return "\(userID)-\(accountID)"
        }

        if let userID, let organizationID {
            return "\(userID)-\(organizationID)"
        }

        if let userID, let planType, OpenAIAuthClaims.isSharedWorkspacePlan(planType) {
            return "\(userID)-\(planType)"
        }

        if let userID {
            return userID
        }

        if let accountID {
            return accountID
        }

        if let subject, let organizationID {
            return "\(subject)-\(organizationID)"
        }

        if let subject, let planType, OpenAIAuthClaims.isSharedWorkspacePlan(planType) {
            return "\(subject)-\(planType)"
        }

        return subject ?? email
    }

    var workspaceKey: String? {
        if let userID, let accountID {
            return "user:\(userID)|account:\(accountID)"
        }

        if let userID, let organizationID {
            return "user:\(userID)|organization:\(organizationID)"
        }

        if let userID, let planType, OpenAIAuthClaims.isSharedWorkspacePlan(planType) {
            return "user:\(userID)|plan:\(planType.lowercased())"
        }

        if let accountID {
            return "account:\(accountID)"
        }

        if let subject, let organizationID {
            return "subject:\(subject)|organization:\(organizationID)"
        }

        if let subject, let planType, OpenAIAuthClaims.isSharedWorkspacePlan(planType) {
            return "subject:\(subject)|plan:\(planType.lowercased())"
        }

        return nil
    }

    var userKey: String? {
        if let userID {
            return "user:\(userID)"
        }

        if let subject {
            return "subject:\(subject)"
        }

        if let email {
            return "email:\(email.lowercased())"
        }

        return nil
    }

    var canUseUserFallback: Bool {
        accountID == nil
            && organizationID == nil
            && !OpenAIAuthClaims.isSharedWorkspacePlan(planType)
    }

    var isSpecificEnoughForIDMatch: Bool {
        userID != nil
            || accountID != nil
            || organizationID != nil
            || OpenAIAuthClaims.isSharedWorkspacePlan(planType)
    }
}

enum OpenAIAuthClaims {
    private nonisolated static let authNamespace = "https://api.openai.com/auth"
    private nonisolated static let profileNamespace = "https://api.openai.com/profile"

    nonisolated static func accountID(from claims: [String: Any]?) -> String? {
        firstNonEmpty(
            authString("chatgpt_account_id", from: claims),
            authString("account_id", from: claims),
            claims?["account_id"] as? String
        )
    }

    nonisolated static func userID(from claims: [String: Any]?) -> String? {
        firstNonEmpty(
            authString("chatgpt_user_id", from: claims),
            authString("user_id", from: claims),
            claims?["user_id"] as? String
        )
    }

    nonisolated static func subject(from claims: [String: Any]?) -> String? {
        firstNonEmpty(claims?["sub"] as? String)
    }

    nonisolated static func planType(from claims: [String: Any]?) -> String? {
        firstNonEmpty(
            authString("chatgpt_plan_type", from: claims),
            authString("plan_type", from: claims)
        )
    }

    nonisolated static func authDate(_ key: String, from claims: [String: Any]?) -> Date? {
        guard let text = authString(key, from: claims) else {
            return nil
        }

        return CodexUsageFormat.parseDate(text)
    }

    nonisolated static func profileString(_ key: String, from claims: [String: Any]?) -> String? {
        guard let profile = claims?[profileNamespace] as? [String: Any] else {
            return nil
        }

        return firstNonEmpty(profile[key] as? String)
    }

    nonisolated static func defaultOrganizationID(from claims: [String: Any]?) -> String? {
        guard let organizations = authObject(from: claims)?["organizations"] as? [[String: Any]] else {
            return nil
        }

        let defaultOrganization = organizations.first { organization in
            organization["is_default"] as? Bool == true
        }

        return firstNonEmpty(
            defaultOrganization?["id"] as? String,
            organizations.first?["id"] as? String
        )
    }

    nonisolated static func sanitizedAccountID(_ value: String?, subject: String?) -> String? {
        guard let value = firstNonEmpty(value) else {
            return nil
        }

        if let subject, value == subject {
            return nil
        }

        return value
    }

    nonisolated static func isSharedWorkspacePlan(_ value: String?) -> Bool {
        guard let value else {
            return false
        }

        let normalized = value
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: " ", with: "-")
        return normalized.contains("team")
            || normalized.contains("business")
            || normalized.contains("enterprise")
            || normalized.contains("edu")
    }

    private nonisolated static func authString(_ key: String, from claims: [String: Any]?) -> String? {
        firstNonEmpty(authObject(from: claims)?[key] as? String)
    }

    private nonisolated static func authObject(from claims: [String: Any]?) -> [String: Any]? {
        claims?[authNamespace] as? [String: Any]
    }
}

enum JWTClaims {
    nonisolated static func decode(_ token: String) -> [String: Any]? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else {
            return nil
        }

        guard let payloadData = base64URLDecode(String(parts[1])),
              let object = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any]
        else {
            return nil
        }

        return object
    }

    private nonisolated static func base64URLDecode(_ value: String) -> Data? {
        var base64 = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        while base64.count % 4 != 0 {
            base64.append("=")
        }

        return Data(base64Encoded: base64)
    }
}
