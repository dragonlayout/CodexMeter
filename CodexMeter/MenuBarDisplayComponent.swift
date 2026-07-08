import Foundation

enum MenuBarDisplayWidgetType: String, CaseIterable, Codable, Identifiable {
    case label = "label"
    case percentText = "percent_text"
    case countdownText = "countdown_text"
    case twoLineText = "two_line_text"
    case batteryIcon = "battery_icon"
    case verticalBatteryIcon = "vertical_battery_icon"
    case ringIcon = "ring_icon"
    case pieIcon = "pie_icon"

    // Legacy Stats-style combined widgets kept for decoding older preferences.
    case text = "text"
    case mini = "mini"
    case memory = "memory"
    case batteryDetails = "battery_details"

    var id: String {
        rawValue
    }
}

struct MenuBarDisplayComponentDefinition: Identifiable, Equatable {
    let type: MenuBarDisplayWidgetType
    let title: String
    let preview: MenuBarDisplayComponentPreview

    var id: MenuBarDisplayWidgetType {
        type
    }
}

enum MenuBarDisplayComponentPreview: Equatable {
    case label
    case percentText
    case countdownText
    case twoLineText
    case batteryIcon
    case verticalBatteryIcon
    case ringIcon
    case pieIcon
}

enum MenuBarDisplayComponentCatalog {
    static let all: [MenuBarDisplayComponentDefinition] = [
        MenuBarDisplayComponentDefinition(
            type: .label,
            title: "Scope label widget",
            preview: .label
        ),
        MenuBarDisplayComponentDefinition(
            type: .percentText,
            title: "Percent text widget",
            preview: .percentText
        ),
        MenuBarDisplayComponentDefinition(
            type: .countdownText,
            title: "Countdown text widget",
            preview: .countdownText
        ),
        MenuBarDisplayComponentDefinition(
            type: .twoLineText,
            title: "Two-line text widget",
            preview: .twoLineText
        ),
        MenuBarDisplayComponentDefinition(
            type: .batteryIcon,
            title: "Battery icon widget",
            preview: .batteryIcon
        ),
        MenuBarDisplayComponentDefinition(
            type: .verticalBatteryIcon,
            title: "Bar chart widget",
            preview: .verticalBatteryIcon
        ),
        MenuBarDisplayComponentDefinition(
            type: .ringIcon,
            title: "Ring icon widget",
            preview: .ringIcon
        ),
        MenuBarDisplayComponentDefinition(
            type: .pieIcon,
            title: "Pie icon widget",
            preview: .pieIcon
        )
    ]

    static var types: [MenuBarDisplayWidgetType] {
        all.map(\.type)
    }

    static func definition(for type: MenuBarDisplayWidgetType) -> MenuBarDisplayComponentDefinition? {
        all.first { $0.type == type }
    }
}
