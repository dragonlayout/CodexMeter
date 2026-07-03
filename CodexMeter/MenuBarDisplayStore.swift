import Combine
import Foundation

enum MenuBarDisplayMetric: String, CaseIterable, Codable, Identifiable {
    case appIcon
    case activeAccount
    case plan
    case fiveHourQuota
    case weeklyQuota
    case resetCredits
    case todayTokens
    case todayCost
    case weekTokens
    case weekCost
    case monthTokens
    case monthCost
    case refreshState

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .appIcon:
            return "App icon"
        case .activeAccount:
            return "Active account"
        case .plan:
            return "Plan"
        case .fiveHourQuota:
            return "5H quota"
        case .weeklyQuota:
            return "Weekly quota"
        case .resetCredits:
            return "Reset credits"
        case .todayTokens:
            return "Today tokens"
        case .todayCost:
            return "Today cost"
        case .weekTokens:
            return "Week tokens"
        case .weekCost:
            return "Week cost"
        case .monthTokens:
            return "Month tokens"
        case .monthCost:
            return "Month cost"
        case .refreshState:
            return "Refresh state"
        }
    }

    var shortLabel: String {
        switch self {
        case .appIcon:
            return ""
        case .activeAccount:
            return "Acct"
        case .plan:
            return "Plan"
        case .fiveHourQuota:
            return "5H"
        case .weeklyQuota:
            return "W"
        case .resetCredits:
            return "R"
        case .todayTokens:
            return "T"
        case .todayCost:
            return "$"
        case .weekTokens:
            return "Wk"
        case .weekCost:
            return "Wk$"
        case .monthTokens:
            return "M"
        case .monthCost:
            return "M$"
        case .refreshState:
            return "Sync"
        }
    }

    var descriptiveLabel: String {
        switch self {
        case .appIcon:
            return ""
        case .activeAccount:
            return "Account"
        case .plan:
            return "Plan"
        case .fiveHourQuota:
            return "5H"
        case .weeklyQuota:
            return "Weekly"
        case .resetCredits:
            return "Resets"
        case .todayTokens:
            return "Today"
        case .todayCost:
            return "Today"
        case .weekTokens:
            return "Week"
        case .weekCost:
            return "Week"
        case .monthTokens:
            return "Month"
        case .monthCost:
            return "Month"
        case .refreshState:
            return "Sync"
        }
    }

    var symbolName: String {
        switch self {
        case .appIcon:
            return "chart.bar.xaxis"
        case .activeAccount:
            return "person.crop.circle"
        case .plan:
            return "tag"
        case .fiveHourQuota:
            return "gauge.with.dots.needle.50percent"
        case .weeklyQuota:
            return "calendar"
        case .resetCredits:
            return "arrow.counterclockwise.circle"
        case .todayTokens:
            return "clock"
        case .todayCost:
            return "dollarsign.circle"
        case .weekTokens:
            return "calendar.badge.clock"
        case .weekCost:
            return "dollarsign.arrow.circlepath"
        case .monthTokens:
            return "calendar.badge.clock"
        case .monthCost:
            return "creditcard"
        case .refreshState:
            return "arrow.triangle.2.circlepath"
        }
    }
}

enum MenuBarDisplaySeparator: String, CaseIterable, Codable, Identifiable {
    case dot
    case slash
    case space

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .dot:
            return "Dot"
        case .slash:
            return "Slash"
        case .space:
            return "Space"
        }
    }

    var value: String {
        switch self {
        case .dot:
            return " · "
        case .slash:
            return " / "
        case .space:
            return "  "
        }
    }
}

extension MenuBarDisplayMetric {
    static var selectableCases: [MenuBarDisplayMetric] {
        [
            .fiveHourQuota,
            .weeklyQuota,
            .resetCredits
        ]
    }

    static var defaultCases: [MenuBarDisplayMetric] {
        [
            .fiveHourQuota,
            .weeklyQuota
        ]
    }
}

struct MenuBarDisplayConfiguration: Codable, Equatable {
    var metrics: [MenuBarDisplayMetric]
    var widgets: [MenuBarDisplayWidgetType]
    var showDescriptiveLabels: Bool
    var separator: MenuBarDisplaySeparator

    static let `default` = MenuBarDisplayConfiguration(
        metrics: MenuBarDisplayMetric.defaultCases,
        widgets: [.text],
        showDescriptiveLabels: false,
        separator: .dot
    )

    init(
        metrics: [MenuBarDisplayMetric],
        widgets: [MenuBarDisplayWidgetType],
        showDescriptiveLabels: Bool,
        separator: MenuBarDisplaySeparator
    ) {
        self.metrics = metrics
        self.widgets = widgets
        self.showDescriptiveLabels = showDescriptiveLabels
        self.separator = separator
    }

    private enum CodingKeys: String, CodingKey {
        case metrics
        case widgets
        case showDescriptiveLabels
        case separator
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        metrics = try container.decodeIfPresent([MenuBarDisplayMetric].self, forKey: .metrics) ?? Self.default.metrics
        widgets = try container.decodeIfPresent([MenuBarDisplayWidgetType].self, forKey: .widgets) ?? Self.default.widgets
        showDescriptiveLabels = try container.decodeIfPresent(Bool.self, forKey: .showDescriptiveLabels) ?? Self.default.showDescriptiveLabels
        separator = try container.decodeIfPresent(MenuBarDisplaySeparator.self, forKey: .separator) ?? Self.default.separator
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(metrics, forKey: .metrics)
        try container.encode(widgets, forKey: .widgets)
        try container.encode(showDescriptiveLabels, forKey: .showDescriptiveLabels)
        try container.encode(separator, forKey: .separator)
    }
}

struct MenuBarDisplaySnapshot {
    var activeAccount: CodexAccount?
    var quota: CodexQuotaSnapshot
    var usage: CodexUsageSummary
    var isRefreshingQuota: Bool
    var latestRefreshDate: Date?
}

struct MenuBarDisplayRender: Equatable {
    var widgets: [MenuBarDisplayWidgetType]
    var showsIcon: Bool
    var title: String
    var tooltip: String
}

@MainActor
final class MenuBarDisplayStore: ObservableObject {
    @Published private(set) var configuration: MenuBarDisplayConfiguration

    private let defaults: UserDefaults
    private let storageKey = "MenuBarDisplayConfiguration.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(MenuBarDisplayConfiguration.self, from: data) {
            configuration = Self.normalized(decoded)
        } else {
            configuration = .default
        }
    }

    func setMetric(_ metric: MenuBarDisplayMetric, enabled: Bool) {
        if enabled {
            if !configuration.metrics.contains(metric) {
                configuration.metrics.append(metric)
            }
        } else {
            configuration.metrics.removeAll { $0 == metric }
        }

        save()
    }

    func moveMetric(_ metric: MenuBarDisplayMetric, direction: Int) {
        guard direction != 0,
              let index = configuration.metrics.firstIndex(of: metric)
        else {
            return
        }

        let newIndex = index + direction
        guard configuration.metrics.indices.contains(newIndex) else {
            return
        }

        configuration.metrics.swapAt(index, newIndex)
        save()
    }

    func moveMetric(_ metric: MenuBarDisplayMetric, before target: MenuBarDisplayMetric?) {
        guard let currentIndex = configuration.metrics.firstIndex(of: metric) else {
            return
        }

        var metrics = configuration.metrics
        let movedMetric = metrics.remove(at: currentIndex)

        if let target,
           let targetIndex = metrics.firstIndex(of: target) {
            metrics.insert(movedMetric, at: targetIndex)
        } else {
            metrics.append(movedMetric)
        }

        configuration.metrics = metrics
        save()
    }

    func setWidget(_ widget: MenuBarDisplayWidgetType, enabled: Bool) {
        if enabled {
            if !configuration.widgets.contains(widget) {
                configuration.widgets.append(widget)
            }
        } else {
            configuration.widgets.removeAll { $0 == widget }
        }

        save()
    }

    func moveWidget(_ widget: MenuBarDisplayWidgetType, before target: MenuBarDisplayWidgetType?) {
        guard let currentIndex = configuration.widgets.firstIndex(of: widget) else {
            return
        }

        var widgets = configuration.widgets
        let movedWidget = widgets.remove(at: currentIndex)

        if let target,
           let targetIndex = widgets.firstIndex(of: target) {
            widgets.insert(movedWidget, at: targetIndex)
        } else {
            widgets.append(movedWidget)
        }

        configuration.widgets = widgets
        save()
    }

    func setShowDescriptiveLabels(_ value: Bool) {
        configuration.showDescriptiveLabels = value
        save()
    }

    func setSeparator(_ value: MenuBarDisplaySeparator) {
        configuration.separator = value
        save()
    }

    func render(snapshot: MenuBarDisplaySnapshot) -> MenuBarDisplayRender {
        configuration.render(snapshot: snapshot)
    }

    private func save() {
        configuration = Self.normalized(configuration)
        if let data = try? JSONEncoder().encode(configuration) {
            defaults.set(data, forKey: storageKey)
        }
    }

    private static func normalized(_ configuration: MenuBarDisplayConfiguration) -> MenuBarDisplayConfiguration {
        var normalized = configuration
        var seen: Set<MenuBarDisplayMetric> = []
        normalized.metrics = configuration.metrics.filter { metric in
            guard MenuBarDisplayMetric.selectableCases.contains(metric) else {
                return false
            }
            guard !seen.contains(metric) else {
                return false
            }
            seen.insert(metric)
            return true
        }
        if normalized.metrics.isEmpty {
            normalized.metrics = MenuBarDisplayMetric.defaultCases
        }

        var seenWidgets: Set<MenuBarDisplayWidgetType> = []
        normalized.widgets = configuration.widgets.filter { widget in
            guard MenuBarDisplayComponentCatalog.types.contains(widget) else {
                return false
            }
            guard !seenWidgets.contains(widget) else {
                return false
            }
            seenWidgets.insert(widget)
            return true
        }
        if normalized.widgets.isEmpty {
            normalized.widgets = MenuBarDisplayConfiguration.default.widgets
        }

        return normalized
    }
}

extension MenuBarDisplayConfiguration {
    func render(snapshot: MenuBarDisplaySnapshot) -> MenuBarDisplayRender {
        let segments = metrics
            .compactMap { $0.renderedText(snapshot: snapshot, showDescriptiveLabels: showDescriptiveLabels) }
        let title = segments.joined(separator: separator.value)

        return MenuBarDisplayRender(
            widgets: widgets,
            showsIcon: widgets.contains(.icon),
            title: title,
            tooltip: tooltip(snapshot: snapshot)
        )
    }

    private func tooltip(snapshot: MenuBarDisplaySnapshot) -> String {
        var lines = ["CodexMeter"]

        if let account = snapshot.activeAccount {
            lines.append("Account: \(CodexAccountDisplay.email(for: account))")
            lines.append("Plan: \(CodexAccountDisplay.plan(for: account, quotaPlan: snapshot.quota.planType).displayName)")
        } else {
            lines.append("No active Codex account")
        }

        lines.append("5H: \(snapshot.quota.fiveHourWindow)")
        lines.append("Weekly: \(snapshot.quota.weeklyWindow)")
        lines.append("Today: \(snapshot.usage.today.formattedTokens), \(snapshot.usage.today.formattedCost)")

        if snapshot.isRefreshingQuota {
            lines.append("Refreshing quota state...")
        } else if let latest = snapshot.latestRefreshDate {
            lines.append("Updated: \(latest.formatted(date: .omitted, time: .standard))")
        }

        return lines.joined(separator: "\n")
    }
}

private extension MenuBarDisplayMetric {
    func renderedText(snapshot: MenuBarDisplaySnapshot, showDescriptiveLabels: Bool) -> String? {
        switch self {
        case .appIcon:
            return nil
        case .activeAccount:
            guard let account = snapshot.activeAccount else {
                return segment(value: "Signed out", showDescriptiveLabels: showDescriptiveLabels)
            }
            return segment(value: shortAccountName(CodexAccountDisplay.email(for: account)), showDescriptiveLabels: showDescriptiveLabels)
        case .plan:
            guard let account = snapshot.activeAccount else {
                return segment(value: "No plan", showDescriptiveLabels: showDescriptiveLabels)
            }
            return segment(
                value: CodexAccountDisplay.plan(for: account, quotaPlan: snapshot.quota.planType).displayName,
                showDescriptiveLabels: showDescriptiveLabels
            )
        case .fiveHourQuota:
            return segment(value: quotaText(snapshot.quota.fiveHourMeter), showDescriptiveLabels: showDescriptiveLabels)
        case .weeklyQuota:
            return segment(value: quotaText(snapshot.quota.weeklyMeter), showDescriptiveLabels: showDescriptiveLabels)
        case .resetCredits:
            let value = snapshot.quota.resetCredits.availableCount.map(String.init) ?? statusText(snapshot.quota.resetCredits.statusText)
            return segment(value: value, showDescriptiveLabels: showDescriptiveLabels)
        case .todayTokens:
            return segment(value: snapshot.usage.today.formattedTokens, showDescriptiveLabels: showDescriptiveLabels)
        case .todayCost:
            return segment(value: snapshot.usage.today.formattedCost, showDescriptiveLabels: showDescriptiveLabels)
        case .weekTokens:
            return segment(value: snapshot.usage.week.formattedTokens, showDescriptiveLabels: showDescriptiveLabels)
        case .weekCost:
            return segment(value: snapshot.usage.week.formattedCost, showDescriptiveLabels: showDescriptiveLabels)
        case .monthTokens:
            return segment(value: snapshot.usage.month.formattedTokens, showDescriptiveLabels: showDescriptiveLabels)
        case .monthCost:
            return segment(value: snapshot.usage.month.formattedCost, showDescriptiveLabels: showDescriptiveLabels)
        case .refreshState:
            let value = snapshot.isRefreshingQuota ? "Refreshing" : "Idle"
            return segment(value: value, showDescriptiveLabels: showDescriptiveLabels)
        }
    }

    func segment(value: String, showDescriptiveLabels: Bool) -> String {
        let label = showDescriptiveLabels ? descriptiveLabel : shortLabel

        guard !label.isEmpty else {
            return value
        }

        if self == .todayCost, !showDescriptiveLabels {
            return value
        }

        return "\(label) \(value)"
    }

    func quotaText(_ meter: CodexQuotaMeterSnapshot) -> String {
        meter.remainingPercent.map { "\($0)%" } ?? statusText(meter.statusText)
    }

    func statusText(_ text: String) -> String {
        switch text {
        case "Sign in to load":
            return "Sign in"
        case "Not loaded":
            return "--"
        case "Unavailable":
            return "N/A"
        default:
            return text
        }
    }

    func shortAccountName(_ value: String) -> String {
        guard let atIndex = value.firstIndex(of: "@") else {
            return value
        }

        let localPart = String(value[..<atIndex])
        return localPart.isEmpty ? value : localPart
    }
}
