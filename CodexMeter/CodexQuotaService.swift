import Foundation

struct CodexRemoteQuotaSnapshot: Equatable {
    var planType: String?
    var fiveHour: CodexRemoteRateWindow?
    var weekly: CodexRemoteRateWindow?
}

struct CodexRemoteRateWindow: Equatable {
    var usedPercent: Int
    var resetDate: Date?

    var remainingPercent: Int {
        max(0, min(100, 100 - usedPercent))
    }
}

struct CodexRemoteResetCreditsSnapshot: Equatable {
    var availableCount: Int
    var nextExpiryDate: Date?
    var expiryDates: [Date]
    var credits: [CodexRemoteResetCredit]
}

struct CodexRemoteResetCredit: Equatable {
    var grantedAt: Date?
    var expiresAt: Date
}

enum CodexQuotaServiceError: LocalizedError {
    case missingAccessToken
    case httpStatus(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingAccessToken:
            return "The active account does not include an access token."
        case .httpStatus(let statusCode, let detail):
            return detail.isEmpty ? "Quota request failed with HTTP \(statusCode)." : "Quota request failed with HTTP \(statusCode): \(detail)"
        case .invalidResponse:
            return "Quota response was invalid."
        }
    }

    var isUnauthorized: Bool {
        if case .httpStatus(let statusCode, _) = self {
            return statusCode == 401
        }
        return false
    }
}

struct CodexQuotaService {
    private let baseURL = URL(string: "https://chatgpt.com/backend-api")!
    private let session: URLSession

    nonisolated init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchQuota(auth: JSONValue) async throws -> CodexRemoteQuotaSnapshot {
        let data = try await data(path: "wham/usage", auth: auth)
        return try CodexRemoteQuotaSnapshot.decode(from: data)
    }

    func fetchResetCredits(auth: JSONValue) async throws -> CodexRemoteResetCreditsSnapshot {
        let data = try await data(path: "wham/rate-limit-reset-credits", auth: auth)
        return try CodexRemoteResetCreditsSnapshot.decode(from: data)
    }

    private func data(path: String, auth: JSONValue) async throws -> Data {
        guard let accessToken = auth.value(at: ["tokens", "access_token"])?.stringValue else {
            throw CodexQuotaServiceError.missingAccessToken
        }

        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.timeoutInterval = 20
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let accountID = auth.value(at: ["tokens", "account_id"])?.stringValue,
           !accountID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            request.setValue(accountID, forHTTPHeaderField: "ChatGPT-Account-Id")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CodexQuotaServiceError.invalidResponse
        }
        logResponse(path: path, statusCode: http.statusCode, data: data)

        guard 200..<300 ~= http.statusCode else {
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw CodexQuotaServiceError.httpStatus(http.statusCode, detail)
        }

        return data
    }

    private func logResponse(path: String, statusCode: Int, data: Data) {
        let body = Self.prettyJSONString(from: data)
            ?? String(data: data, encoding: .utf8)
            ?? "<non-UTF8 body, \(data.count) bytes>"

        print("""
        [CodexQuotaService] \(path) HTTP \(statusCode) response JSON:
        \(body)
        """)
    }

    private static func prettyJSONString(from data: Data) -> String? {
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            JSONSerialization.isValidJSONObject(object),
            let prettyData = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        else {
            return nil
        }

        return String(data: prettyData, encoding: .utf8)
    }
}

private extension CodexRemoteQuotaSnapshot {
    static func decode(from data: Data) throws -> CodexRemoteQuotaSnapshot {
        let response = try JSONDecoder().decode(QuotaResponse.self, from: data)
        let primaryWindow = response.rateLimit.primaryWindow
        let secondaryWindow = response.rateLimit.secondaryWindow
        let windows = [primaryWindow, secondaryWindow].compactMap { $0 }

        var fiveHourIndex = windows.firstIndex { $0.limitWindowSeconds == 18_000 }
        var weeklyIndex = windows.firstIndex { $0.limitWindowSeconds == 604_800 }

        // Prefer explicit durations, then fall back to the API's primary/secondary order.
        // This keeps a short-window quota visible when the server changes its duration
        // instead of treating every non-18,000-second window as unavailable.
        if fiveHourIndex == nil {
            fiveHourIndex = windows.indices.first { $0 != weeklyIndex }
        }
        if weeklyIndex == nil {
            weeklyIndex = windows.indices.reversed().first { $0 != fiveHourIndex }
        }

        let fiveHourWindow = fiveHourIndex.map { windows[$0] }
        let weeklyWindow = weeklyIndex.map { windows[$0] }

        return CodexRemoteQuotaSnapshot(
            planType: response.planType,
            fiveHour: fiveHourWindow?.remoteWindow,
            weekly: weeklyWindow?.remoteWindow
        )
    }
}

private extension CodexRemoteResetCreditsSnapshot {
    static func decode(from data: Data, now: Date = Date()) throws -> CodexRemoteResetCreditsSnapshot {
        let response = try JSONDecoder().decode(ResetCreditsResponse.self, from: data)
        let available = response.credits.filter {
            ($0.status ?? "available")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() == "available"
        }
        let credits = available.compactMap { credit -> CodexRemoteResetCredit? in
            guard let expiresAt = credit.expiresAt, expiresAt > now else {
                return nil
            }

            return CodexRemoteResetCredit(
                grantedAt: credit.grantedAt,
                expiresAt: expiresAt
            )
        }
        .sorted { $0.expiresAt < $1.expiresAt }
        let expiryDates = credits.map(\.expiresAt)

        return CodexRemoteResetCreditsSnapshot(
            availableCount: response.availableCount ?? available.count,
            nextExpiryDate: expiryDates.first,
            expiryDates: expiryDates,
            credits: credits
        )
    }
}

private struct QuotaResponse: Decodable {
    var planType: String?
    var rateLimit: RateLimitResponse

    enum CodingKeys: String, CodingKey {
        case planType = "plan_type"
        case rateLimit = "rate_limit"
    }
}

private struct RateLimitResponse: Decodable {
    var primaryWindow: WindowResponse
    var secondaryWindow: WindowResponse?

    enum CodingKeys: String, CodingKey {
        case primaryWindow = "primary_window"
        case secondaryWindow = "secondary_window"
    }
}

private struct WindowResponse: Decodable {
    var limitWindowSeconds: Int?
    var usedPercent: Int
    var resetAt: Int

    enum CodingKeys: String, CodingKey {
        case limitWindowSeconds = "limit_window_seconds"
        case usedPercent = "used_percent"
        case resetAt = "reset_at"
    }

    var remoteWindow: CodexRemoteRateWindow {
        CodexRemoteRateWindow(
            usedPercent: max(0, min(100, usedPercent)),
            resetDate: resetAt > 0 ? Date(timeIntervalSince1970: TimeInterval(resetAt)) : nil
        )
    }
}

private struct ResetCreditsResponse: Decodable {
    var availableCount: Int?
    var credits: [ResetCreditResponse]

    enum CodingKeys: String, CodingKey {
        case availableCount = "available_count"
        case credits
    }

    init(from decoder: Decoder) throws {
        if var array = try? decoder.unkeyedContainer() {
            var values: [ResetCreditResponse] = []
            while !array.isAtEnd {
                values.append(try array.decode(ResetCreditResponse.self))
            }
            availableCount = nil
            credits = values
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        availableCount = try container.decodeIfPresent(Int.self, forKey: .availableCount)
        credits = (try? container.decodeIfPresent([ResetCreditResponse].self, forKey: .credits)) ?? []
    }
}

private struct ResetCreditResponse: Decodable {
    var status: String?
    var grantedAt: Date?
    var expiresAt: Date?

    enum CodingKeys: String, CodingKey {
        case status
        case grantedAt = "granted_at"
        case expiresAt = "expires_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        grantedAt = Self.decodeDate(container, key: .grantedAt)
        expiresAt = Self.decodeDate(container, key: .expiresAt)
    }

    private static func decodeDate<K: CodingKey>(_ container: KeyedDecodingContainer<K>, key: K) -> Date? {
        if let seconds = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Date(timeIntervalSince1970: seconds)
        }

        if let text = try? container.decodeIfPresent(String.self, forKey: key) {
            return CodexUsageFormat.parseDate(text)
        }

        return nil
    }
}
