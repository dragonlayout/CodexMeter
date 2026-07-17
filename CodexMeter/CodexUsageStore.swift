import Combine
import Foundation

enum CodexQuotaDisplayText {
    static let missingValue = "—"
}

struct CodexTokenCounts: Equatable {
    var input = 0
    var cachedInput = 0
    var output = 0

    static let zero = CodexTokenCounts()

    var total: Int {
        input + output
    }

    static func + (lhs: CodexTokenCounts, rhs: CodexTokenCounts) -> CodexTokenCounts {
        CodexTokenCounts(
            input: lhs.input + rhs.input,
            cachedInput: lhs.cachedInput + rhs.cachedInput,
            output: lhs.output + rhs.output
        )
    }
}

struct CodexUsagePeriodSummary: Equatable {
    var tokens = CodexTokenCounts.zero
    var estimatedUSD: Double = 0

    var formattedTokens: String {
        CodexUsageFormat.compact(tokens.total)
    }

    var formattedCost: String {
        CodexUsageFormat.money(estimatedUSD)
    }
}

struct CodexUsageSummary: Equatable {
    var today = CodexUsagePeriodSummary()
    var week = CodexUsagePeriodSummary()
    var month = CodexUsagePeriodSummary()
}

@MainActor
final class CodexUsageStore: ObservableObject {
    @Published private(set) var summary = CodexUsageSummary()

    func refresh() {
        summary = CodexUsageSummary()
    }
}

enum CodexUsageFormat {
    static func compact(_ value: Int) -> String {
        let number = Double(value)

        if value >= 1_000_000 {
            return String(format: "%.1fM", number / 1_000_000)
        }

        if value >= 1_000 {
            return String(format: "%.0fK", number / 1_000)
        }

        return "\(value)"
    }

    static func money(_ value: Double) -> String {
        if value > 0 && value < 0.01 {
            return "<$0.01"
        }

        return String(format: "$%.2f", value)
    }

    static func parseDate(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()

        if let date = formatter.date(from: value) {
            return date
        }

        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value)
    }
}

struct CodexQuotaSnapshot: Equatable {
    var fiveHourWindow: String
    var weeklyWindow: String
    var resetHint: String
    var fiveHourMeter: CodexQuotaMeterSnapshot
    var weeklyMeter: CodexQuotaMeterSnapshot
    var resetCredits: CodexResetCreditsSnapshot
    var planType: String?
    var lastRefreshDate: Date?
    var lastAttemptDate: Date?
    var lastError: String?

    var isStale: Bool {
        lastError != nil && lastRefreshDate != nil
    }

    var hasSuccessfulData: Bool {
        lastRefreshDate != nil
    }

    static let signedOut = CodexQuotaSnapshot(
        fiveHourWindow: "Sign in to load",
        weeklyWindow: "Sign in to load",
        resetHint: "No active Codex account",
        fiveHourMeter: .signedOut(title: "5H"),
        weeklyMeter: .signedOut(title: "Weekly"),
        resetCredits: .signedOut,
        planType: nil,
        lastRefreshDate: nil,
        lastAttemptDate: nil,
        lastError: nil
    )

    static func notLoaded(for account: CodexAccount) -> CodexQuotaSnapshot {
        if account.kind != .chatgptOAuth {
            return CodexQuotaSnapshot(
                fiveHourWindow: "Not supported",
                weeklyWindow: "Not supported",
                resetHint: "Not supported",
                fiveHourMeter: .unsupported(title: "5H"),
                weeklyMeter: .unsupported(title: "Weekly"),
                resetCredits: .unsupported,
                planType: nil,
                lastRefreshDate: nil,
                lastAttemptDate: nil,
                lastError: nil
            )
        }

        return CodexQuotaSnapshot(
            fiveHourWindow: "Not loaded",
            weeklyWindow: "Not loaded",
            resetHint: "Not loaded",
            fiveHourMeter: .pending(title: "5H"),
            weeklyMeter: .pending(title: "Weekly"),
            resetCredits: .pending,
            planType: nil,
            lastRefreshDate: nil,
            lastAttemptDate: nil,
            lastError: nil
        )
    }

    func displayMeter(_ meter: CodexQuotaMeterSnapshot, now: Date = Date()) -> CodexQuotaMeterSnapshot {
        guard isStale,
              let resetDate = meter.resetDate,
              resetDate <= now
        else {
            return meter
        }

        return CodexQuotaMeterSnapshot(
            title: meter.title,
            remainingPercent: nil,
            resetDate: nil,
            statusText: "Awaiting update"
        )
    }

    func displayResetCredits(now: Date = Date()) -> CodexResetCreditsSnapshot {
        resetCredits.displaySnapshot(at: now)
    }
}

struct CodexQuotaMeterSnapshot: Equatable {
    var title: String
    var remainingPercent: Int?
    var resetDate: Date?
    var statusText: String

    static func signedOut(title: String) -> CodexQuotaMeterSnapshot {
        CodexQuotaMeterSnapshot(
            title: title,
            remainingPercent: nil,
            resetDate: nil,
            statusText: "Sign in to load"
        )
    }

    static func pending(title: String) -> CodexQuotaMeterSnapshot {
        CodexQuotaMeterSnapshot(
            title: title,
            remainingPercent: nil,
            resetDate: nil,
            statusText: "Not loaded"
        )
    }

    static func unavailable(title: String) -> CodexQuotaMeterSnapshot {
        CodexQuotaMeterSnapshot(
            title: title,
            remainingPercent: nil,
            resetDate: nil,
            statusText: "Not available"
        )
    }

    static func unsupported(title: String) -> CodexQuotaMeterSnapshot {
        CodexQuotaMeterSnapshot(
            title: title,
            remainingPercent: nil,
            resetDate: nil,
            statusText: "Not supported"
        )
    }
}

struct CodexResetCreditsSnapshot: Equatable {
    var availableCount: Int?
    var nextExpiryDate: Date?
    var expiryDates: [Date]
    var credits: [CodexResetCreditSnapshot]
    var statusText: String

    static let signedOut = CodexResetCreditsSnapshot(
        availableCount: nil,
        nextExpiryDate: nil,
        expiryDates: [],
        credits: [],
        statusText: "Sign in to load"
    )

    static let pending = CodexResetCreditsSnapshot(
        availableCount: nil,
        nextExpiryDate: nil,
        expiryDates: [],
        credits: [],
        statusText: "Not loaded"
    )

    static let unsupported = CodexResetCreditsSnapshot(
        availableCount: nil,
        nextExpiryDate: nil,
        expiryDates: [],
        credits: [],
        statusText: "Not supported"
    )

    func displaySnapshot(at now: Date = Date()) -> CodexResetCreditsSnapshot {
        let knownNextExpiryDate = nextExpiryDate
            ?? credits.map(\.expiresAt).min()
            ?? expiryDates.min()

        guard let knownNextExpiryDate, knownNextExpiryDate <= now else {
            return self
        }

        let futureCredits = credits
            .filter { $0.expiresAt > now }
            .sorted { $0.expiresAt < $1.expiresAt }
        let futureExpiryDates: [Date]
        if futureCredits.isEmpty {
            futureExpiryDates = expiryDates
                .filter { $0 > now }
                .sorted()
        } else {
            futureExpiryDates = futureCredits.map(\.expiresAt)
        }

        return CodexResetCreditsSnapshot(
            availableCount: nil,
            nextExpiryDate: futureExpiryDates.first,
            expiryDates: futureExpiryDates,
            credits: futureCredits,
            statusText: availableCount.map { "Last known: \($0)" } ?? statusText
        )
    }
}

struct CodexResetCreditSnapshot: Equatable {
    var grantedAt: Date?
    var expiresAt: Date

    func remainingLifetimeFraction(at now: Date) -> Double? {
        guard let grantedAt else {
            return nil
        }

        let lifetime = expiresAt.timeIntervalSince(grantedAt)
        guard lifetime > 0 else {
            return nil
        }

        return max(0, min(1, expiresAt.timeIntervalSince(now) / lifetime))
    }

    var lifetime: TimeInterval? {
        guard let grantedAt else {
            return nil
        }

        let value = expiresAt.timeIntervalSince(grantedAt)
        return value > 0 ? value : nil
    }
}

@MainActor
final class CodexQuotaStore: ObservableObject {
    @Published private(set) var snapshot = CodexQuotaSnapshot.signedOut
    @Published private(set) var accountSnapshots: [String: CodexQuotaSnapshot] = [:]

    func refreshPlaceholder(activeAccount: CodexAccount?) {
        guard let activeAccount else {
            snapshot = .signedOut
            return
        }

        if let cached = accountSnapshots[activeAccount.id] {
            snapshot = cached
            return
        }

        snapshot = .notLoaded(for: activeAccount)
    }

    func apply(quota: CodexRemoteQuotaSnapshot?, resetCredits: CodexRemoteResetCreditsSnapshot?, activeAccount: CodexAccount?) {
        guard let activeAccount else {
            snapshot = .signedOut
            return
        }

        let next = Self.makeSnapshot(quota: quota, resetCredits: resetCredits)
        snapshot = next
        accountSnapshots[activeAccount.id] = next
    }

    func applyAccountQuota(
        _ quota: CodexRemoteQuotaSnapshot?,
        resetCredits: CodexRemoteResetCreditsSnapshot? = nil,
        account: CodexAccount
    ) {
        accountSnapshots[account.id] = Self.makeSnapshot(quota: quota, resetCredits: resetCredits)
    }

    func applyError(_ message: String, activeAccount: CodexAccount?) {
        guard let activeAccount else {
            snapshot = .signedOut
            return
        }

        let previous = accountSnapshots[activeAccount.id]
        let next = Self.errorSnapshot(message, account: activeAccount, previous: previous)
        snapshot = next
        accountSnapshots[activeAccount.id] = next
    }

    func applyAccountError(_ message: String, account: CodexAccount) {
        accountSnapshots[account.id] = Self.errorSnapshot(
            message,
            account: account,
            previous: accountSnapshots[account.id]
        )
    }

    func snapshot(for account: CodexAccount) -> CodexQuotaSnapshot {
        accountSnapshots[account.id] ?? .notLoaded(for: account)
    }

    func removeAccountSnapshot(id: String) {
        accountSnapshots[id] = nil
    }

    private static func makeSnapshot(
        quota: CodexRemoteQuotaSnapshot?,
        resetCredits remoteResetCredits: CodexRemoteResetCreditsSnapshot?
    ) -> CodexQuotaSnapshot {
        let fiveHourMeter: CodexQuotaMeterSnapshot
        let weeklyMeter: CodexQuotaMeterSnapshot
        if let quota {
            fiveHourMeter = quota.fiveHour?.panelMeter(title: "5H") ?? .unavailable(title: "5H")
            weeklyMeter = quota.weekly?.panelMeter(title: "Weekly") ?? .unavailable(title: "Weekly")
        } else {
            fiveHourMeter = .pending(title: "5H")
            weeklyMeter = .pending(title: "Weekly")
        }
        let resetCredits = remoteResetCredits.map {
            CodexResetCreditsSnapshot(
                availableCount: $0.availableCount,
                nextExpiryDate: $0.nextExpiryDate,
                expiryDates: $0.expiryDates,
                credits: $0.credits.map {
                    CodexResetCreditSnapshot(
                        grantedAt: $0.grantedAt,
                        expiresAt: $0.expiresAt
                    )
                },
                statusText: "\($0.availableCount) available"
            )
        } ?? .pending

        let refreshDate = Date()
        return CodexQuotaSnapshot(
            fiveHourWindow: fiveHourMeter.remainingPercent.map { "\($0)% left" } ?? fiveHourMeter.statusText,
            weeklyWindow: weeklyMeter.remainingPercent.map { "\($0)% left" } ?? weeklyMeter.statusText,
            resetHint: resetCredits.availableCount.map { "\($0) available" } ?? resetCredits.statusText,
            fiveHourMeter: fiveHourMeter,
            weeklyMeter: weeklyMeter,
            resetCredits: resetCredits,
            planType: quota?.planType,
            lastRefreshDate: refreshDate,
            lastAttemptDate: refreshDate,
            lastError: nil
        )
    }

    private static func errorSnapshot(
        _ message: String,
        account: CodexAccount,
        previous: CodexQuotaSnapshot?
    ) -> CodexQuotaSnapshot {
        let attemptDate = Date()

        if var previous, previous.hasSuccessfulData {
            previous.lastAttemptDate = attemptDate
            previous.lastError = message
            return previous
        }

        let statusText = account.kind == .chatgptOAuth ? "Unavailable" : "Not supported"

        return CodexQuotaSnapshot(
            fiveHourWindow: "Unavailable",
            weeklyWindow: "Unavailable",
            resetHint: message,
            fiveHourMeter: CodexQuotaMeterSnapshot(
                title: "5H",
                remainingPercent: nil,
                resetDate: nil,
                statusText: statusText
            ),
            weeklyMeter: CodexQuotaMeterSnapshot(
                title: "Weekly",
                remainingPercent: nil,
                resetDate: nil,
                statusText: statusText
            ),
            resetCredits: CodexResetCreditsSnapshot(
                availableCount: nil,
                nextExpiryDate: nil,
                expiryDates: [],
                credits: [],
                statusText: statusText
            ),
            planType: nil,
            lastRefreshDate: nil,
            lastAttemptDate: attemptDate,
            lastError: message
        )
    }
}

private extension CodexRemoteRateWindow {
    func panelMeter(title: String) -> CodexQuotaMeterSnapshot {
        CodexQuotaMeterSnapshot(
            title: title,
            remainingPercent: remainingPercent,
            resetDate: resetDate,
            statusText: "\(remainingPercent)% left"
        )
    }
}
