import AppKit
import ObjectiveC.runtime

extension NSSplitViewItem {
    @nonobjc private static let codexMeterSettingsSwizzler: Void = {
        let originalSelector = #selector(getter: canCollapse)
        let swizzledSelector = #selector(getter: codexMeterSettingsCanCollapse)

        guard
            let originalMethod = class_getInstanceMethod(NSSplitViewItem.self, originalSelector),
            let swizzledMethod = class_getInstanceMethod(NSSplitViewItem.self, swizzledSelector)
        else {
            return
        }

        method_exchangeImplementations(originalMethod, swizzledMethod)
    }()

    @objc private var codexMeterSettingsCanCollapse: Bool {
        if viewController.view.window?.identifier?.rawValue == SettingsWindowController.windowIdentifier {
            return false
        }

        return self.codexMeterSettingsCanCollapse
    }

    static func swizzleForCodexMeterSettings() {
        _ = codexMeterSettingsSwizzler
    }
}
