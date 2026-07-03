import Foundation

enum MenuBarDisplayWidgetType: String, CaseIterable, Codable, Identifiable {
    case icon = "icon"
    case text = "text"
    case mini = "mini"
    case barChart = "bar_chart"
    case lineChart = "line_chart"
    case pieChart = "pie_chart"
    case stack = "stack"
    case state = "state"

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
    case icon
    case text
    case mini
    case barChart
    case lineChart
    case pieChart
    case stack
    case state
}

enum MenuBarDisplayComponentCatalog {
    static let all: [MenuBarDisplayComponentDefinition] = [
        MenuBarDisplayComponentDefinition(
            type: .text,
            title: "Text widget",
            preview: .text
        ),
        MenuBarDisplayComponentDefinition(
            type: .mini,
            title: "Mini widget",
            preview: .mini
        ),
        MenuBarDisplayComponentDefinition(
            type: .barChart,
            title: "Bar chart widget",
            preview: .barChart
        ),
        MenuBarDisplayComponentDefinition(
            type: .lineChart,
            title: "Line chart widget",
            preview: .lineChart
        ),
        MenuBarDisplayComponentDefinition(
            type: .pieChart,
            title: "Pie chart widget",
            preview: .pieChart
        ),
        MenuBarDisplayComponentDefinition(
            type: .stack,
            title: "Stack widget",
            preview: .stack
        ),
        MenuBarDisplayComponentDefinition(
            type: .state,
            title: "State widget",
            preview: .state
        ),
        MenuBarDisplayComponentDefinition(
            type: .icon,
            title: "App icon",
            preview: .icon
        )
    ]

    static var types: [MenuBarDisplayWidgetType] {
        all.map(\.type)
    }

    static func definition(for type: MenuBarDisplayWidgetType) -> MenuBarDisplayComponentDefinition? {
        all.first { $0.type == type }
    }
}
