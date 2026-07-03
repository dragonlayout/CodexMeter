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
    var sessionFileCount = 0
    var archivedSessionFileCount = 0
    var totalBytes: Int64 = 0
    var newestSessionDate: Date?
    var today = CodexUsagePeriodSummary()
    var week = CodexUsagePeriodSummary()
    var month = CodexUsagePeriodSummary()

    var totalFileCount: Int {
        sessionFileCount + archivedSessionFileCount
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
}

@MainActor
final class CodexUsageStore: ObservableObject {
    @Published private(set) var summary = CodexUsageSummary()
    @Published private(set) var lastRefreshDate: Date?

    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func refresh() {
        var next = CodexUsageSummary()
        let calendar = Calendar.current
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? todayStart
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? todayStart

        scan(
            directory: AppStoragePaths.codexSessionsDirectory,
            archived: false,
            todayStart: todayStart,
            weekStart: weekStart,
            monthStart: monthStart,
            into: &next
        )
        scan(
            directory: AppStoragePaths.codexArchivedSessionsDirectory,
            archived: true,
            todayStart: todayStart,
            weekStart: weekStart,
            monthStart: monthStart,
            into: &next
        )
        summary = next
        lastRefreshDate = now
    }

    private func scan(
        directory: URL,
        archived: Bool,
        todayStart: Date,
        weekStart: Date,
        monthStart: Date,
        into summary: inout CodexUsageSummary
    ) {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for case let fileURL as URL in enumerator {
            guard ["jsonl", "json"].contains(fileURL.pathExtension.lowercased()) else {
                continue
            }

            guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                  values.isRegularFile == true
            else {
                continue
            }

            if archived {
                summary.archivedSessionFileCount += 1
            } else {
                summary.sessionFileCount += 1
            }

            summary.totalBytes += Int64(values.fileSize ?? 0)

            if let modified = values.contentModificationDate,
               summary.newestSessionDate == nil || modified > summary.newestSessionDate! {
                summary.newestSessionDate = modified
            }

            guard fileURL.pathExtension.lowercased() == "jsonl" else {
                continue
            }

            if let modified = values.contentModificationDate,
               modified < monthStart.addingTimeInterval(-2 * 24 * 60 * 60) {
                continue
            }

            scanUsage(
                fileURL,
                todayStart: todayStart,
                weekStart: weekStart,
                monthStart: monthStart,
                into: &summary
            )
        }
    }

    private func scanUsage(
        _ fileURL: URL,
        todayStart: Date,
        weekStart: Date,
        monthStart: Date,
        into summary: inout CodexUsageSummary
    ) {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8) else {
            return
        }

        var currentModel = "unknown-model"

        for line in text.split(separator: "\n") {
            guard let record = CodexUsageRecord.parse(String(line)) else {
                continue
            }

            if let contextModel = record.contextModel {
                currentModel = contextModel
            }

            guard record.timestamp >= monthStart,
                  let tokens = record.tokens
            else {
                continue
            }

            let model = record.model ?? currentModel
            let cost = CodexUsagePricing.estimatedUSD(model: model, tokens: tokens)
            add(tokens: tokens, cost: cost, to: &summary.month)

            if record.timestamp >= weekStart {
                add(tokens: tokens, cost: cost, to: &summary.week)
            }

            if record.timestamp >= todayStart {
                add(tokens: tokens, cost: cost, to: &summary.today)
            }
        }
    }

    private func add(tokens: CodexTokenCounts, cost: Double, to period: inout CodexUsagePeriodSummary) {
        period.tokens = period.tokens + tokens
        period.estimatedUSD += cost
    }
}

private struct CodexUsageRecord {
    var timestamp: Date
    var model: String?
    var contextModel: String?
    var tokens: CodexTokenCounts?

    static func parse(_ line: String) -> CodexUsageRecord? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else {
            return nil
        }

        let timestampText = object["timestamp"] as? String ?? ""
        guard let timestamp = CodexUsageFormat.parseDate(timestampText) else {
            return nil
        }

        let payload = object["payload"] as? [String: Any]
        let turnContext = object["turn_context"] as? [String: Any]
        let contextModel = object["type"] as? String == "turn_context" ? payload?["model"] as? String : nil
        let model = turnContext?["model"] as? String ?? payload?["model"] as? String

        return CodexUsageRecord(
            timestamp: timestamp,
            model: model,
            contextModel: contextModel,
            tokens: tokenCounts(from: payload)
        )
    }

    private static func tokenCounts(from payload: [String: Any]?) -> CodexTokenCounts? {
        guard let info = payload?["info"] as? [String: Any],
              let usage = info["last_token_usage"] as? [String: Any]
        else {
            return nil
        }

        return CodexTokenCounts(
            input: intValue(usage["input_tokens"]),
            cachedInput: intValue(usage["cached_input_tokens"]),
            output: intValue(usage["output_tokens"]) + intValue(usage["reasoning_output_tokens"])
        )
    }

    private static func intValue(_ value: Any?) -> Int {
        if let value = value as? Int {
            return value
        }

        if let value = value as? Double {
            return Int(value)
        }

        if let value = value as? NSNumber {
            return value.intValue
        }

        return 0
    }
}

private enum CodexUsagePricing {
    private struct Price {
        let inputPerMillion: Double
        let cachedInputPerMillion: Double
        let outputPerMillion: Double
    }

    static func estimatedUSD(model: String, tokens: CodexTokenCounts) -> Double {
        let price = price(for: model) ?? Price(inputPerMillion: 5, cachedInputPerMillion: 0.5, outputPerMillion: 30)
        let uncachedInput = max(0, tokens.input - tokens.cachedInput)

        return Double(uncachedInput) / 1_000_000 * price.inputPerMillion
            + Double(tokens.cachedInput) / 1_000_000 * price.cachedInputPerMillion
            + Double(tokens.output) / 1_000_000 * price.outputPerMillion
    }

    private static func price(for model: String) -> Price? {
        let key = model.lowercased()

        if key.contains("gpt-5.3-codex") || key.contains("gpt-5.2-codex") {
            return Price(inputPerMillion: 1.75, cachedInputPerMillion: 0.175, outputPerMillion: 14)
        }

        if key.contains("gpt-5.5") {
            return Price(inputPerMillion: 5, cachedInputPerMillion: 0.5, outputPerMillion: 30)
        }

        if key.contains("gpt-5") {
            return Price(inputPerMillion: 1.25, cachedInputPerMillion: 0.125, outputPerMillion: 10)
        }

        return nil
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
}

@MainActor
final class CodexQuotaStore: ObservableObject {
    @Published private(set) var snapshot = CodexQuotaSnapshot.signedOut

    func refreshPlaceholder(
        activeAccount: CodexAccount?,
        checkedAccountCount: Int = 0,
        refreshedAccountCount: Int = 0,
        failedAccountCount: Int = 0
    ) {
        guard let activeAccount else {
            snapshot = .signedOut
            return
        }

        let resetHint: String
        if activeAccount.kind != .chatgptOAuth {
            resetHint = "API key accounts do not expose ChatGPT quota"
        } else if checkedAccountCount > 0 {
            resetHint = "Quota endpoint pending; checked \(checkedAccountCount), refreshed \(refreshedAccountCount), failed \(failedAccountCount)"
        } else {
            resetHint = "Quota endpoint pending"
        }

        snapshot = CodexQuotaSnapshot(
            fiveHourWindow: "Ready to refresh",
            weeklyWindow: "Ready to refresh",
            resetHint: resetHint,
            fiveHourMeter: .pending(title: "5H"),
            weeklyMeter: .pending(title: "Weekly"),
            resetCredits: .pending,
            planType: nil,
            lastRefreshDate: Date()
        )
    }

    func apply(quota: CodexRemoteQuotaSnapshot?, resetCredits: CodexRemoteResetCreditsSnapshot?, activeAccount: CodexAccount?) {
        guard activeAccount != nil else {
            snapshot = .signedOut
            return
        }

        let fiveHourMeter = quota?.fiveHour.panelMeter(title: "5H") ?? .pending(title: "5H")
        let weeklyMeter = quota?.weekly?.panelMeter(title: "Weekly") ?? .pending(title: "Weekly")
        let resetCredits = resetCredits.map {
            CodexResetCreditsSnapshot(
                availableCount: $0.availableCount,
                nextExpiryDate: $0.nextExpiryDate,
                statusText: "\($0.availableCount) available"
            )
        } ?? .pending

        snapshot = CodexQuotaSnapshot(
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

    func applyError(_ message: String, activeAccount: CodexAccount?) {
        guard let activeAccount else {
            snapshot = .signedOut
            return
        }

        snapshot = CodexQuotaSnapshot(
            fiveHourWindow: "Unavailable",
            weeklyWindow: "Unavailable",
            resetHint: message,
            fiveHourMeter: CodexQuotaMeterSnapshot(
                title: "5H",
                remainingPercent: nil,
                resetDate: nil,
                statusText: "Unavailable"
            ),
            weeklyMeter: CodexQuotaMeterSnapshot(
                title: "Weekly",
                remainingPercent: nil,
                resetDate: nil,
                statusText: "Unavailable"
            ),
            resetCredits: CodexResetCreditsSnapshot(
                availableCount: nil,
                nextExpiryDate: nil,
                statusText: activeAccount.kind == .chatgptOAuth ? "Unavailable" : "Not supported"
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
