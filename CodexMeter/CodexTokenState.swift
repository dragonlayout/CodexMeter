import Foundation

enum CodexTokenRefreshReason: Equatable {
    case missingAccessToken
    case accessTokenExpired
    case accessTokenExpiringSoon
    case missingLastRefresh
    case staleLastRefresh

    var message: String {
        switch self {
        case .missingAccessToken:
            return "access token is missing"
        case .accessTokenExpired:
            return "access token has expired"
        case .accessTokenExpiringSoon:
            return "access token is expiring soon"
        case .missingLastRefresh:
            return "last_refresh is missing"
        case .staleLastRefresh:
            return "last_refresh is stale"
        }
    }
}

struct CodexTokenState: Equatable {
    nonisolated static let accessTokenRefreshLeeway: TimeInterval = 5 * 60
    nonisolated static let staleRefreshInterval: TimeInterval = 7 * 24 * 60 * 60

    let accessTokenExpirationDate: Date?
    let lastRefreshDate: Date?
    let refreshReason: CodexTokenRefreshReason?

    nonisolated var needsRefresh: Bool {
        refreshReason != nil
    }

    nonisolated static func evaluate(auth: JSONValue, now: Date = Date()) -> CodexTokenState {
        let accessToken = auth.value(at: ["tokens", "access_token"])?.stringValue
        let expiresAt = accessToken.flatMap(accessTokenExpirationDate)
        let lastRefresh = auth.value(at: ["last_refresh"])?.stringValue.flatMap(parseISO8601Date)

        let refreshReason: CodexTokenRefreshReason?
        if accessToken == nil {
            refreshReason = .missingAccessToken
        } else if let expiresAt, expiresAt <= now {
            refreshReason = .accessTokenExpired
        } else if let expiresAt, expiresAt <= now.addingTimeInterval(accessTokenRefreshLeeway) {
            refreshReason = .accessTokenExpiringSoon
        } else if lastRefresh == nil {
            refreshReason = .missingLastRefresh
        } else if let lastRefresh, now.timeIntervalSince(lastRefresh) >= staleRefreshInterval {
            refreshReason = .staleLastRefresh
        } else {
            refreshReason = nil
        }

        return CodexTokenState(
            accessTokenExpirationDate: expiresAt,
            lastRefreshDate: lastRefresh,
            refreshReason: refreshReason
        )
    }

    private nonisolated static func accessTokenExpirationDate(_ token: String) -> Date? {
        guard let claims = JWTClaims.decode(token),
              let exp = claims["exp"]
        else {
            return nil
        }

        if let number = exp as? NSNumber {
            return Date(timeIntervalSince1970: number.doubleValue)
        }

        if let double = exp as? Double {
            return Date(timeIntervalSince1970: double)
        }

        if let integer = exp as? Int {
            return Date(timeIntervalSince1970: TimeInterval(integer))
        }

        return nil
    }

    private nonisolated static func parseISO8601Date(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()

        if let date = formatter.date(from: value) {
            return date
        }

        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value)
    }
}
