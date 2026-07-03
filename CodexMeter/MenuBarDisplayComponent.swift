import Foundation

enum MenuBarDisplayWidgetType: String, CaseIterable, Codable, Identifiable {
    case text = "text"
    case mini = "mini"
    case memory = "memory"
    case batteryDetails = "battery_details"
    case label = "label"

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
    case text
    case mini
    case memory
    case batteryDetails
    case label
}

enum MenuBarDisplayComponentCatalog {
    static let all: [MenuBarDisplayComponentDefinition] = [
        MenuBarDisplayComponentDefinition(
            type: .memory,
            title: "Memory widget",
            preview: .memory
        ),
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
            type: .batteryDetails,
            title: "Battery details widget",
            preview: .batteryDetails
        ),
        MenuBarDisplayComponentDefinition(
            type: .label,
            title: "Label widget",
            preview: .label
        )
    ]

    static var types: [MenuBarDisplayWidgetType] {
        all.map(\.type)
    }

    static func definition(for type: MenuBarDisplayWidgetType) -> MenuBarDisplayComponentDefinition? {
        all.first { $0.type == type }
    }
}
