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
    var moduleID: MenuBarDisplayModuleID? {
        switch self {
        case .fiveHourQuota:
            return .fiveHour
        case .weeklyQuota:
            return .weekly
        default:
            return nil
        }
    }
}

enum MenuBarDisplayModuleID: String, CaseIterable, Codable, Identifiable, Hashable {
    case fiveHour = "five_hour"
    case weekly

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .fiveHour:
            return "5H"
        case .weekly:
            return "Week"
        }
    }

    var shortLabel: String {
        switch self {
        case .fiveHour:
            return "5H"
        case .weekly:
            return "W"
        }
    }

    var descriptiveLabel: String {
        switch self {
        case .fiveHour:
            return "5H"
        case .weekly:
            return "Weekly"
        }
    }

    var statsTitle: String {
        shortLabel
    }

    var verticalLabel: String {
        switch self {
        case .fiveHour:
            return "5H"
        case .weekly:
            return "WK"
        }
    }
}

struct MenuBarDisplayModuleConfiguration: Codable, Equatable, Identifiable {
    var id: MenuBarDisplayModuleID
    var isEnabled: Bool
    var widgets: [MenuBarDisplayWidgetType]
    var mergeWidgets: Bool
    var popupEnabled: Bool
    var notificationsEnabled: Bool

    static func `default`(_ id: MenuBarDisplayModuleID) -> MenuBarDisplayModuleConfiguration {
        MenuBarDisplayModuleConfiguration(
            id: id,
            isEnabled: true,
            widgets: [.label, .twoLineText],
            mergeWidgets: false,
            popupEnabled: true,
            notificationsEnabled: true
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case isEnabled
        case widgets
        case mergeWidgets
        case popupEnabled
        case notificationsEnabled
    }

    init(
        id: MenuBarDisplayModuleID,
        isEnabled: Bool,
        widgets: [MenuBarDisplayWidgetType],
        mergeWidgets: Bool,
        popupEnabled: Bool,
        notificationsEnabled: Bool
    ) {
        self.id = id
        self.isEnabled = isEnabled
        self.widgets = widgets
        self.mergeWidgets = mergeWidgets
        self.popupEnabled = popupEnabled
        self.notificationsEnabled = notificationsEnabled
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(MenuBarDisplayModuleID.self, forKey: .id)
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        widgets = try container.decodeIfPresent([MenuBarDisplayWidgetType].self, forKey: .widgets) ?? Self.default(id).widgets
        mergeWidgets = try container.decodeIfPresent(Bool.self, forKey: .mergeWidgets) ?? Self.default(id).mergeWidgets
        popupEnabled = try container.decodeIfPresent(Bool.self, forKey: .popupEnabled) ?? true
        notificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
    }
}

struct MenuBarDisplayConfiguration: Codable, Equatable {
    var modules: [MenuBarDisplayModuleConfiguration]
    var showDescriptiveLabels: Bool
    var separator: MenuBarDisplaySeparator

    static let `default` = MenuBarDisplayConfiguration(
        modules: MenuBarDisplayModuleID.allCases.map(MenuBarDisplayModuleConfiguration.default),
        showDescriptiveLabels: false,
        separator: .dot
    )

    init(
        modules: [MenuBarDisplayModuleConfiguration],
        showDescriptiveLabels: Bool,
        separator: MenuBarDisplaySeparator
    ) {
        self.modules = modules
        self.showDescriptiveLabels = showDescriptiveLabels
        self.separator = separator
    }

    private enum CodingKeys: String, CodingKey {
        case modules
        case showDescriptiveLabels
        case separator

        // v1/v2 migration keys.
        case metrics
        case widgets
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showDescriptiveLabels = try container.decodeIfPresent(Bool.self, forKey: .showDescriptiveLabels) ?? Self.default.showDescriptiveLabels
        separator = try container.decodeIfPresent(MenuBarDisplaySeparator.self, forKey: .separator) ?? Self.default.separator

        if let modules = try container.decodeIfPresent([MenuBarDisplayModuleConfiguration].self, forKey: .modules) {
            self.modules = modules
        } else {
            let legacyMetrics = try container.decodeIfPresent([MenuBarDisplayMetric].self, forKey: .metrics)
                ?? [.fiveHourQuota, .weeklyQuota]
            let legacyWidgetRawValues = try container.decodeIfPresent([String].self, forKey: .widgets) ?? []
            let legacyWidgets = legacyWidgetRawValues.compactMap(MenuBarDisplayWidgetType.init(rawValue:))
            self.modules = Self.modulesFromLegacy(metrics: legacyMetrics, widgets: legacyWidgets)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(modules, forKey: .modules)
        try container.encode(showDescriptiveLabels, forKey: .showDescriptiveLabels)
        try container.encode(separator, forKey: .separator)
    }

    private static func modulesFromLegacy(
        metrics: [MenuBarDisplayMetric],
        widgets: [MenuBarDisplayWidgetType]
    ) -> [MenuBarDisplayModuleConfiguration] {
        let activeIDs = Set(metrics.compactMap(\.moduleID))
        let cleanWidgets = Self.normalizedWidgets(widgets)

        return MenuBarDisplayModuleID.allCases.map { id in
            var module = MenuBarDisplayModuleConfiguration.default(id)
            module.isEnabled = activeIDs.contains(id)
            module.widgets = cleanWidgets.isEmpty ? module.widgets : cleanWidgets
            return module
        }
    }

    static func normalizedWidgets(_ widgets: [MenuBarDisplayWidgetType]) -> [MenuBarDisplayWidgetType] {
        var seen: Set<MenuBarDisplayWidgetType> = []
        let modernWidgets = widgets.flatMap(\.modernReplacement)
        return modernWidgets.filter { widget in
            guard MenuBarDisplayComponentCatalog.types.contains(widget) else {
                return false
            }
            guard !seen.contains(widget) else {
                return false
            }
            seen.insert(widget)
            return true
        }
    }
}

private extension MenuBarDisplayWidgetType {
    var modernReplacement: [MenuBarDisplayWidgetType] {
        switch self {
        case .text:
            return [.percentText]
        case .mini:
            return [.percentText]
        case .memory:
            return [.twoLineText]
        case .batteryDetails:
            return [.twoLineText]
        default:
            return [self]
        }
    }
}

struct MenuBarDisplaySnapshot {
    var activeAccount: CodexAccount?
    var quota: CodexQuotaSnapshot
    var usage: CodexUsageSummary
    var isRefreshingQuota: Bool
    var latestRefreshDate: Date?
}

struct MenuBarDisplayModuleRender: Equatable, Identifiable {
    var id: MenuBarDisplayModuleID
    var widgets: [MenuBarDisplayWidgetType]
    var mergeWidgets: Bool
    var text: String
    var percentText: String
    var percent: Double
    var percentage: Double?
    var resetMinutes: Int?
    var resetDate: Date?
    var resetText: String
}

struct MenuBarDisplayRender: Equatable {
    var modules: [MenuBarDisplayModuleRender]
    var showsIcon: Bool
    var title: String
    var tooltip: String

    var widgets: [MenuBarDisplayWidgetType] {
        modules.flatMap(\.widgets)
    }
}

@MainActor
final class MenuBarDisplayStore: ObservableObject {
    @Published private(set) var configuration: MenuBarDisplayConfiguration

    private let defaults: UserDefaults
    private let storageKey = "MenuBarDisplayConfiguration.v3"
    private let legacyStorageKeys = [
        "MenuBarDisplayConfiguration.v2",
        "MenuBarDisplayConfiguration.v1"
    ]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(MenuBarDisplayConfiguration.self, from: data) {
            configuration = Self.normalized(decoded)
        } else if let decoded = legacyStorageKeys.compactMap({ key -> MenuBarDisplayConfiguration? in
            guard let data = defaults.data(forKey: key) else {
                return nil
            }
            return try? JSONDecoder().decode(MenuBarDisplayConfiguration.self, from: data)
        }).first {
            configuration = Self.normalized(decoded)
            save()
        } else {
            configuration = .default
        }
    }

    func setMetric(_ metric: MenuBarDisplayMetric, enabled: Bool) {
        guard let moduleID = metric.moduleID else {
            return
        }
        setModule(moduleID, enabled: enabled)
    }

    func moveMetric(_ metric: MenuBarDisplayMetric, direction: Int) {
        guard direction != 0,
              let moduleID = metric.moduleID,
              let index = configuration.modules.firstIndex(where: { $0.id == moduleID })
        else {
            return
        }

        let newIndex = index + direction
        guard configuration.modules.indices.contains(newIndex) else {
            return
        }

        configuration.modules.swapAt(index, newIndex)
        save()
    }

    func moveMetric(_ metric: MenuBarDisplayMetric, before target: MenuBarDisplayMetric?) {
        guard let moduleID = metric.moduleID else {
            return
        }
        moveModule(moduleID, before: target?.moduleID)
    }

    func setModule(_ moduleID: MenuBarDisplayModuleID, enabled: Bool) {
        guard let index = configuration.modules.firstIndex(where: { $0.id == moduleID }) else {
            return
        }

        configuration.modules[index].isEnabled = enabled
        save()
    }

    func moveModule(_ moduleID: MenuBarDisplayModuleID, before target: MenuBarDisplayModuleID?) {
        guard let currentIndex = configuration.modules.firstIndex(where: { $0.id == moduleID }) else {
            return
        }

        var modules = configuration.modules
        let movedModule = modules.remove(at: currentIndex)

        if let target,
           let targetIndex = modules.firstIndex(where: { $0.id == target }) {
            modules.insert(movedModule, at: targetIndex)
        } else {
            modules.append(movedModule)
        }

        configuration.modules = modules
        save()
    }

    func setWidget(_ widget: MenuBarDisplayWidgetType, enabled: Bool, in moduleID: MenuBarDisplayModuleID) {
        guard let index = configuration.modules.firstIndex(where: { $0.id == moduleID }) else {
            return
        }

        if enabled {
            if !configuration.modules[index].widgets.contains(widget) {
                configuration.modules[index].widgets.append(widget)
            }
        } else {
            configuration.modules[index].widgets.removeAll { $0 == widget }
        }

        save()
    }

    func setWidget(_ widget: MenuBarDisplayWidgetType, enabled: Bool) {
        MenuBarDisplayModuleID.allCases.forEach { moduleID in
            setWidget(widget, enabled: enabled, in: moduleID)
        }
    }

    func moveWidget(
        _ widget: MenuBarDisplayWidgetType,
        before target: MenuBarDisplayWidgetType?,
        in moduleID: MenuBarDisplayModuleID
    ) {
        guard let moduleIndex = configuration.modules.firstIndex(where: { $0.id == moduleID }),
              let currentIndex = configuration.modules[moduleIndex].widgets.firstIndex(of: widget)
        else {
            return
        }

        var widgets = configuration.modules[moduleIndex].widgets
        let movedWidget = widgets.remove(at: currentIndex)

        if let target,
           let targetIndex = widgets.firstIndex(of: target) {
            widgets.insert(movedWidget, at: targetIndex)
        } else {
            widgets.append(movedWidget)
        }

        configuration.modules[moduleIndex].widgets = widgets
        save()
    }

    func moveWidget(_ widget: MenuBarDisplayWidgetType, before target: MenuBarDisplayWidgetType?) {
        MenuBarDisplayModuleID.allCases.forEach { moduleID in
            moveWidget(widget, before: target, in: moduleID)
        }
    }

    func setMergeWidgets(_ value: Bool, in moduleID: MenuBarDisplayModuleID) {
        guard let index = configuration.modules.firstIndex(where: { $0.id == moduleID }) else {
            return
        }

        configuration.modules[index].mergeWidgets = value
        save()
    }

    func setPopup(_ value: Bool, in moduleID: MenuBarDisplayModuleID) {
        guard let index = configuration.modules.firstIndex(where: { $0.id == moduleID }) else {
            return
        }

        configuration.modules[index].popupEnabled = value
        save()
    }

    func setNotifications(_ value: Bool, in moduleID: MenuBarDisplayModuleID) {
        guard let index = configuration.modules.firstIndex(where: { $0.id == moduleID }) else {
            return
        }

        configuration.modules[index].notificationsEnabled = value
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
        var seenModules: Set<MenuBarDisplayModuleID> = []
        normalized.modules = configuration.modules.compactMap { module in
            guard !seenModules.contains(module.id) else {
                return nil
            }
            seenModules.insert(module.id)

            var cleanModule = module
            cleanModule.widgets = MenuBarDisplayConfiguration.normalizedWidgets(module.widgets)
            return cleanModule
        }

        MenuBarDisplayModuleID.allCases.forEach { id in
            if !seenModules.contains(id) {
                normalized.modules.append(.default(id))
            }
        }

        return normalized
    }
}

extension MenuBarDisplayConfiguration {
    func module(_ id: MenuBarDisplayModuleID) -> MenuBarDisplayModuleConfiguration {
        modules.first { $0.id == id } ?? .default(id)
    }

    func render(snapshot: MenuBarDisplaySnapshot) -> MenuBarDisplayRender {
        let renderedModules = modules
            .filter(\.isEnabled)
            .compactMap { module -> MenuBarDisplayModuleRender? in
                guard !module.widgets.isEmpty else {
                    return nil
                }
                return module.render(snapshot: snapshot, showDescriptiveLabels: showDescriptiveLabels)
            }
        let title = renderedModules.map(\.text).joined(separator: separator.value)

        return MenuBarDisplayRender(
            modules: renderedModules,
            showsIcon: false,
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

        lines.append("5H: \(tooltipText(for: snapshot.quota.displayMeter(snapshot.quota.fiveHourMeter)))")
        lines.append("Weekly: \(tooltipText(for: snapshot.quota.displayMeter(snapshot.quota.weeklyMeter)))")

        if snapshot.isRefreshingQuota {
            lines.append("Refreshing...")
        } else if let error = snapshot.quota.lastError {
            if let latest = snapshot.latestRefreshDate {
                lines.append("Showing data from: \(latest.formatted(date: .omitted, time: .standard))")
            }
            lines.append("Refresh failed: \(compactError(error))")
        } else if let latest = snapshot.latestRefreshDate {
            lines.append("Updated: \(latest.formatted(date: .omitted, time: .standard))")
        }

        return lines.joined(separator: "\n")
    }

    private func tooltipText(for meter: CodexQuotaMeterSnapshot) -> String {
        guard let remainingPercent = meter.remainingPercent else {
            return meter.statusText
        }

        return "\(remainingPercent)% left"
    }

    private func compactError(_ error: String) -> String {
        let firstLine = error.split(whereSeparator: \.isNewline).first.map(String.init) ?? error
        guard firstLine.count > 160 else {
            return firstLine
        }
        return "\(firstLine.prefix(157))..."
    }
}

private extension MenuBarDisplayModuleConfiguration {
    func render(snapshot: MenuBarDisplaySnapshot, showDescriptiveLabels: Bool) -> MenuBarDisplayModuleRender {
        let meter = snapshot.quota.displayMeter(id.meter(snapshot: snapshot))
        let basePercentText = meter.remainingPercent.map { "\($0)%" } ?? meter.statusText.codexMenuBarStatusText
        let percentText = snapshot.quota.lastError == nil ? basePercentText : "\(basePercentText) ⚠︎"
        let percent = meter.remainingPercent.map { Double(max(0, min(100, $0))) / 100 } ?? 0.5
        let percentage = meter.remainingPercent.map { Double(max(0, min(100, $0))) / 100 }
        let resetMinutes = meter.resetDate.map { max(0, Int($0.timeIntervalSinceNow / 60)) }
        let resetText = meter.resetDate.map { shortDuration(until: $0) } ?? CodexQuotaDisplayText.missingValue
        let label = showDescriptiveLabels ? id.descriptiveLabel : id.shortLabel
        let text = textSummary(
            label: label,
            percentText: percentText,
            resetText: resetText
        )

        return MenuBarDisplayModuleRender(
            id: id,
            widgets: widgets,
            mergeWidgets: mergeWidgets,
            text: text,
            percentText: percentText,
            percent: percent,
            percentage: percentage,
            resetMinutes: resetMinutes,
            resetDate: meter.resetDate,
            resetText: resetText
        )
    }

    func textSummary(label: String, percentText: String, resetText: String) -> String {
        var parts: [String] = []

        widgets.forEach { widget in
            switch widget {
            case .label:
                parts.append(label)
            case .percentText, .mini, .text:
                parts.append(percentText)
            case .countdownText:
                parts.append(resetText)
            case .twoLineText, .memory, .batteryDetails:
                parts.append("\(percentText) \(resetText)")
            case .batteryIcon, .verticalBatteryIcon, .ringIcon, .pieIcon:
                break
            }
        }

        return parts.isEmpty ? "\(label) \(percentText)" : parts.joined(separator: " ")
    }

    func shortDuration(until date: Date, now: Date = Date()) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now)))
        let minutes = seconds / 60
        let hours = minutes / 60
        let days = hours / 24

        if days > 0 {
            return "\(days)d \(hours % 24)h"
        }
        if hours > 0 {
            return "\(hours)h \(minutes % 60)m"
        }
        return "\(max(1, minutes))m"
    }
}

private extension MenuBarDisplayModuleID {
    func meter(snapshot: MenuBarDisplaySnapshot) -> CodexQuotaMeterSnapshot {
        switch self {
        case .fiveHour:
            return snapshot.quota.fiveHourMeter
        case .weekly:
            return snapshot.quota.weeklyMeter
        }
    }
}

private extension String {
    var codexMenuBarStatusText: String {
        switch self {
        case "Sign in to load":
            return "Sign in"
        case "Not loaded":
            return CodexQuotaDisplayText.missingValue
        case "Unavailable", "Not available", "Not supported":
            return CodexQuotaDisplayText.missingValue
        default:
            return self
        }
    }
}
