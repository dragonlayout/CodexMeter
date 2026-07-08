import Foundation

enum CodexPlan: Equatable {
    case free
    case plus
    case pro
    case team
    case business
    case enterprise
    case edu
    case api
    case unknown

    init(rawValue: String?) {
        guard let normalized = rawValue?
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: " ", with: "-")
        else {
            self = .unknown
            return
        }

        if normalized.contains("enterprise") {
            self = .enterprise
        } else if normalized.contains("business") {
            self = .business
        } else if normalized.contains("team") {
            self = .team
        } else if normalized.contains("edu") {
            self = .edu
        } else if normalized.contains("api") {
            self = .api
        } else if normalized.contains("plus") {
            self = .plus
        } else if normalized.contains("pro") {
            self = .pro
        } else if normalized.contains("free") {
            self = .free
        } else {
            self = .unknown
        }
    }

    var displayName: String {
        switch self {
        case .free:
            return "Free"
        case .plus:
            return "Plus"
        case .pro:
            return "Pro"
        case .team:
            return "Team"
        case .business:
            return "Business"
        case .enterprise:
            return "Enterprise"
        case .edu:
            return "Edu"
        case .api:
            return "API"
        case .unknown:
            return "Plan"
        }
    }
}

enum CodexAccountDisplay {
    static func email(for account: CodexAccount) -> String {
        firstNonEmpty(
            identityClaims(account.auth)?.email,
            account.email,
            account.accountId,
            account.displayName
        ) ?? "Unknown account"
    }

    static func plan(for account: CodexAccount, quotaPlan: String? = nil) -> CodexPlan {
        let claims = identityClaims(account.auth)
        return CodexPlan(rawValue: firstNonEmpty(
            quotaPlan,
            claims?.planType,
            account.auth.value(at: ["auth_file_plan_type"])?.stringValue,
            account.auth.value(at: ["plan_type"])?.stringValue
        ))
    }

    static func subscriptionInfo(for account: CodexAccount) -> CodexSubscriptionInfo {
        let claims = identityClaims(account.auth)
        return CodexSubscriptionInfo(
            activeStart: claims?.subscriptionActiveStart,
            activeUntil: claims?.subscriptionActiveUntil,
            lastChecked: claims?.subscriptionLastChecked
        )
    }

    private static func identityClaims(_ auth: JSONValue) -> CodexIdentityClaims? {
        let tokens = auth.value(at: ["tokens"])
        let idClaims = tokens?.value(at: ["id_token"])?.stringValue.flatMap(CodexIdentityClaims.decode)
        let accessClaims = tokens?.value(at: ["access_token"])?.stringValue.flatMap(CodexIdentityClaims.decode)

        return CodexIdentityClaims(
            email: firstNonEmpty(idClaims?.email, accessClaims?.email),
            username: firstNonEmpty(idClaims?.username, accessClaims?.username),
            subject: firstNonEmpty(idClaims?.subject, accessClaims?.subject),
            planType: firstNonEmpty(idClaims?.planType, accessClaims?.planType),
            accountId: firstNonEmpty(idClaims?.accountId, accessClaims?.accountId),
            subscriptionActiveStart: idClaims?.subscriptionActiveStart ?? accessClaims?.subscriptionActiveStart,
            subscriptionActiveUntil: idClaims?.subscriptionActiveUntil ?? accessClaims?.subscriptionActiveUntil,
            subscriptionLastChecked: idClaims?.subscriptionLastChecked ?? accessClaims?.subscriptionLastChecked
        )
    }
}

struct CodexSubscriptionInfo: Equatable {
    var activeStart: Date?
    var activeUntil: Date?
    var lastChecked: Date?

    var hasAnyValue: Bool {
        activeStart != nil || activeUntil != nil || lastChecked != nil
    }
}

struct CodexIdentityClaims: Equatable {
    var email: String?
    var username: String?
    var subject: String?
    var planType: String?
    var accountId: String?
    var subscriptionActiveStart: Date?
    var subscriptionActiveUntil: Date?
    var subscriptionLastChecked: Date?

    nonisolated static func decode(_ token: String) -> CodexIdentityClaims? {
        guard let object = JWTClaims.decode(token) else {
            return nil
        }

        let profile = object["https://api.openai.com/profile"] as? [String: Any]
        let auth = object["https://api.openai.com/auth"] as? [String: Any]

        return CodexIdentityClaims(
            email: firstNonEmpty(object["email"] as? String, profile?["email"] as? String),
            username: firstNonEmpty(
                object["preferred_username"] as? String,
                object["name"] as? String,
                profile?["name"] as? String
            ),
            subject: firstNonEmpty(object["sub"] as? String),
            planType: firstNonEmpty(
                OpenAIAuthClaims.planType(from: object),
                auth?["chatgpt_plan_type"] as? String
            ),
            accountId: firstNonEmpty(
                OpenAIAuthClaims.accountID(from: object),
                auth?["chatgpt_account_id"] as? String,
                auth?["account_id"] as? String
            ),
            subscriptionActiveStart: OpenAIAuthClaims.authDate("chatgpt_subscription_active_start", from: object),
            subscriptionActiveUntil: OpenAIAuthClaims.authDate("chatgpt_subscription_active_until", from: object),
            subscriptionLastChecked: OpenAIAuthClaims.authDate("chatgpt_subscription_last_checked", from: object)
        )
    }
}

nonisolated func firstNonEmpty(_ values: String?...) -> String? {
    values.first { value in
        guard let value else {
            return false
        }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    } ?? nil
}
