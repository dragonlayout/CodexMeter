import Combine
import Foundation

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

    static let signedOut = CodexQuotaSnapshot(
        fiveHourWindow: "Sign in to load",
        weeklyWindow: "Sign in to load",
        resetHint: "No active Codex account",
        fiveHourMeter: .signedOut(title: "5H"),
        weeklyMeter: .signedOut(title: "Weekly"),
        resetCredits: .signedOut,
        planType: nil,
        lastRefreshDate: nil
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
                lastRefreshDate: nil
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
            lastRefreshDate: nil
        )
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
    var statusText: String

    static let signedOut = CodexResetCreditsSnapshot(
        availableCount: nil,
        nextExpiryDate: nil,
        statusText: "Sign in to load"
    )

    static let pending = CodexResetCreditsSnapshot(
        availableCount: nil,
        nextExpiryDate: nil,
        statusText: "Not loaded"
    )

    static let unsupported = CodexResetCreditsSnapshot(
        availableCount: nil,
        nextExpiryDate: nil,
        statusText: "Not supported"
    )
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

        let next = Self.errorSnapshot(message, account: activeAccount)
        snapshot = next
        accountSnapshots[activeAccount.id] = next
    }

    func applyAccountError(_ message: String, account: CodexAccount) {
        accountSnapshots[account.id] = Self.errorSnapshot(message, account: account)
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
        let fiveHourMeter = quota?.fiveHour.panelMeter(title: "5H") ?? .pending(title: "5H")
        let weeklyMeter = quota?.weekly?.panelMeter(title: "Weekly") ?? .pending(title: "Weekly")
        let resetCredits = remoteResetCredits.map {
            CodexResetCreditsSnapshot(
                availableCount: $0.availableCount,
                nextExpiryDate: $0.nextExpiryDate,
                statusText: "\($0.availableCount) available"
            )
        } ?? .pending

        return CodexQuotaSnapshot(
            fiveHourWindow: fiveHourMeter.remainingPercent.map { "\($0)% left" } ?? fiveHourMeter.statusText,
            weeklyWindow: weeklyMeter.remainingPercent.map { "\($0)% left" } ?? weeklyMeter.statusText,
            resetHint: resetCredits.availableCount.map { "\($0) available" } ?? resetCredits.statusText,
            fiveHourMeter: fiveHourMeter,
            weeklyMeter: weeklyMeter,
            resetCredits: resetCredits,
            planType: quota?.planType,
            lastRefreshDate: Date()
        )
    }

    private static func errorSnapshot(_ message: String, account: CodexAccount) -> CodexQuotaSnapshot {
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
                statusText: statusText
            ),
            planType: nil,
            lastRefreshDate: Date()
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
