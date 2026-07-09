import Combine
import Foundation

enum QuotaRefreshAccountScope: String, CaseIterable, Codable, Identifiable {
    case activeAccount
    case allAccounts

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .activeAccount:
            return "Active account"
        case .allAccounts:
            return "All accounts"
        }
    }

    var refreshButtonTitle: String {
        switch self {
        case .activeAccount:
            return "Refresh Current"
        case .allAccounts:
            return "Refresh Quotas"
        }
    }

    var refreshMenuTitle: String {
        switch self {
        case .activeAccount:
            return "Refresh Current Quota"
        case .allAccounts:
            return "Refresh Quotas"
        }
    }
}

enum QuotaAutoRefreshInterval: Int, CaseIterable, Codable, Identifiable {
    case off = 0
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900
    case thirtyMinutes = 1_800

    var id: Int {
        rawValue
    }

    var displayName: String {
        switch self {
        case .off:
            return "Off"
        case .oneMinute:
            return "1 minute"
        case .fiveMinutes:
            return "5 minutes"
        case .fifteenMinutes:
            return "15 minutes"
        case .thirtyMinutes:
            return "30 minutes"
        }
    }

    var nanoseconds: UInt64? {
        guard rawValue > 0 else {
            return nil
        }

        return UInt64(rawValue) * 1_000_000_000
    }
}

struct QuotaRefreshConfiguration: Codable, Equatable {
    var manualScope: QuotaRefreshAccountScope
    var autoRefreshScope: QuotaRefreshAccountScope
    var autoRefreshInterval: QuotaAutoRefreshInterval

    static let `default` = QuotaRefreshConfiguration(
        manualScope: .allAccounts,
        autoRefreshScope: .activeAccount,
        autoRefreshInterval: .oneMinute
    )
}

@MainActor
final class QuotaRefreshSettingsStore: ObservableObject {
    @Published private(set) var configuration: QuotaRefreshConfiguration

    private let defaults: UserDefaults
    private let storageKey = "QuotaRefreshConfiguration.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(QuotaRefreshConfiguration.self, from: data) {
            configuration = decoded
        } else {
            configuration = .default
        }
    }

    func setManualScope(_ scope: QuotaRefreshAccountScope) {
        guard configuration.manualScope != scope else {
            return
        }

        configuration.manualScope = scope
        save()
    }

    func setAutoRefreshScope(_ scope: QuotaRefreshAccountScope) {
        guard configuration.autoRefreshScope != scope else {
            return
        }

        configuration.autoRefreshScope = scope
        save()
    }

    func setAutoRefreshInterval(_ interval: QuotaAutoRefreshInterval) {
        guard configuration.autoRefreshInterval != interval else {
            return
        }

        configuration.autoRefreshInterval = interval
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(configuration) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
