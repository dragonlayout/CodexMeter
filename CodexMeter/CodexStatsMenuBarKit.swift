import AppKit
import Foundation

/*
 Portions of this file are copied or adapted from exelban/stats:
 https://github.com/exelban/stats

 MIT License

 Copyright (c) 2019 Serhiy Mytrovtsiy

 Permission is hereby granted, free of charge, to any person obtaining a copy
 of this software and associated documentation files (the "Software"), to deal
 in the Software without restriction, including without limitation the rights
 to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 copies of the Software, and to permit persons to whom the Software is
 furnished to do so, subject to the following conditions:

 The above copyright notice and this permission notice shall be included in all
 copies or substantial portions of the Software.

 THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 SOFTWARE.
 */

// MARK: - Stats Kit compatibility

extension Notification.Name {
    static let codexStatsWidgetSettingsDidChange = Notification.Name("CodexStatsWidgetSettingsDidChange")
}

private func notifyCodexStatsWidgetSettingsDidChange() {
    NotificationCenter.default.post(name: .codexStatsWidgetSettingsDidChange, object: nil)
}

public class Store {
    public static let shared = Store()
    private let defaults = UserDefaults.standard
    private var cache: [String: Any] = [:]
    private let cacheQueue = DispatchQueue(label: "eu.exelban.Stats.Store.cache", attributes: .concurrent)

    public init() {
        self.loadCache()
    }

    private func loadCache() {
        guard let bundleId = Bundle.main.bundleIdentifier,
              let domain = self.defaults.persistentDomain(forName: bundleId) else { return }
        self.cache = domain
    }

    private func getValue<T>(for key: String, type: T.Type) -> T? {
        return self.cacheQueue.sync {
            return self.cache[key] as? T
        }
    }

    private func setValue(_ value: Any?, for key: String) {
        self.cacheQueue.sync(flags: .barrier) {
            self.cache[key] = value
        }

        if let value = value {
            self.defaults.set(value, forKey: key)
        } else {
            self.defaults.removeObject(forKey: key)
        }
    }

    public func exist(key: String) -> Bool {
        return self.cacheQueue.sync {
            self.cache.keys.contains(key) || self.defaults.object(forKey: key) != nil
        }
    }

    public func remove(_ key: String) {
        self.setValue(nil, for: key)
    }

    public func bool(key: String, defaultValue value: Bool) -> Bool {
        return self.getValue(for: key, type: Bool.self) ?? value
    }

    public func string(key: String, defaultValue value: String) -> String {
        return self.getValue(for: key, type: String.self) ?? value
    }

    public func int(key: String, defaultValue value: Int) -> Int {
        return self.getValue(for: key, type: Int.self) ?? value
    }

    public func array(key: String, defaultValue value: [Any]) -> [Any] {
        return self.getValue(for: key, type: [Any].self) ?? value
    }

    public func data(key: String) -> Data? {
        return self.getValue(for: key, type: Data.self)
    }

    public func set(key: String, value: Bool) {
        self.setValue(value, for: key)
    }

    public func set(key: String, value: String) {
        self.setValue(value, for: key)
    }

    public func set(key: String, value: Int) {
        self.setValue(value, for: key)
    }

    public func set(key: String, value: Data) {
        self.setValue(value, for: key)
    }

    public func set(key: String, value: [Any]) {
        self.setValue(value, for: key)
    }
}

public enum Constants {
    public struct Settings {
        public static let margin: CGFloat = 10
    }

    public struct Widget {
        public static var heightOverride: CGFloat?

        public static var width: CGFloat { 32 }
        public static var height: CGFloat {
            if let heightOverride, heightOverride > 0 {
                return heightOverride
            }
            let systemHeight = NSApplication.shared.mainMenu?.menuBarHeight
            return (systemHeight == 0 ? 22 : systemHeight) ?? 22
        }
        public static var margin: CGPoint { CGPoint(x: 0, y: 2) }
        public static var spacing: CGFloat { 2 }
    }
}

public protocol KeyValue_p {
    var key: String { get }
    var value: String { get }
    var additional: Any? { get set }
}

public struct KeyValue_t: KeyValue_p, Equatable {
    public let key: String
    public let value: String
    public var additional: Any?

    public init(key: String, value: String, additional: Any? = nil) {
        self.key = key
        self.value = value
        self.additional = additional
    }

    public static func == (lhs: KeyValue_t, rhs: KeyValue_t) -> Bool {
        lhs.key == rhs.key
    }
}

internal let Alignments: [KeyValue_t] = [
    KeyValue_t(key: "left", value: "Left alignment", additional: NSTextAlignment.left),
    KeyValue_t(key: "center", value: "Center alignment", additional: NSTextAlignment.center),
    KeyValue_t(key: "right", value: "Right alignment", additional: NSTextAlignment.right)
]

internal let BatteryInfo: [KeyValue_t] = [
    KeyValue_t(key: "percentage", value: "Percentage"),
    KeyValue_t(key: "time", value: "Time"),
    KeyValue_t(key: "percentageAndTime", value: "Percentage and time"),
    KeyValue_t(key: "timeAndPercentage", value: "Time and percentage")
]

internal let QuotaPercentModes: [KeyValue_t] = [
    KeyValue_t(key: "remaining", value: "Remaining"),
    KeyValue_t(key: "used", value: "Used")
]

internal let QuotaTextLineItems: [KeyValue_t] = [
    KeyValue_t(key: "percent", value: "Percentage"),
    KeyValue_t(key: "countdown", value: "Countdown"),
    KeyValue_t(key: "resetdate", value: "Reset date"),
    KeyValue_t(key: "hidden", value: "Hidden")
]

internal let QuotaTimeFormats: [KeyValue_t] = [
    KeyValue_t(key: "short", value: "Short"),
    KeyValue_t(key: "long", value: "Long")
]

public struct SColor: KeyValue_p, Equatable {
    public let key: String
    public let value: String
    public var additional: Any?

    private static let customPrefix = "custom:"

    public static func == (lhs: SColor, rhs: SColor) -> Bool {
        return lhs.key == rhs.key
    }

    public static func custom(_ color: NSColor) -> SColor {
        return SColor(key: "\(customPrefix)\(color.hexString)", value: "Custom...", additional: color)
    }

    public var isCustom: Bool {
        return self.key.hasPrefix(SColor.customPrefix)
    }
}

extension SColor: CaseIterable {
    public static var utilization: SColor { return SColor(key: "utilization", value: "Based on utilization", additional: NSColor.black) }
    public static var pressure: SColor { return SColor(key: "pressure", value: "Based on pressure", additional: NSColor.black) }
    public static var cluster: SColor { return SColor(key: "cluster", value: "Based on cluster", additional: NSColor.controlAccentColor) }

    public static var separator1: SColor { return SColor(key: "separator_1", value: "separator_1", additional: NSColor.black) }

    public static var systemAccent: SColor { return SColor(key: "system", value: "System accent", additional: NSColor.controlAccentColor) }
    public static var monochrome: SColor { return SColor(key: "monochrome", value: "Monochrome accent", additional: NSColor.textColor) }

    public static var separator2: SColor { return SColor(key: "separator_2", value: "separator_2", additional: NSColor.black) }

    public static var clear: SColor { return SColor(key: "clear", value: "Clear", additional: NSColor.clear) }
    public static var white: SColor { return SColor(key: "white", value: "White", additional: NSColor.white) }
    public static var black: SColor { return SColor(key: "black", value: "Black", additional: NSColor.black) }
    public static var gray: SColor { return SColor(key: "gray", value: "Gray", additional: NSColor.gray) }
    public static var secondGray: SColor { return SColor(key: "secondGray", value: "Second gray", additional: NSColor.systemGray) }
    public static var darkGray: SColor { return SColor(key: "darkGray", value: "Dark gray", additional: NSColor.darkGray) }
    public static var lightGray: SColor { return SColor(key: "lightGray", value: "Light gray", additional: NSColor.lightGray) }
    public static var red: SColor { return SColor(key: "red", value: "Red", additional: NSColor.red) }
    public static var secondRed: SColor { return SColor(key: "secondRed", value: "Second red", additional: NSColor.systemRed) }
    public static var green: SColor { return SColor(key: "green", value: "Green", additional: NSColor.green) }
    public static var secondGreen: SColor { return SColor(key: "secondGreen", value: "Second green", additional: NSColor.systemGreen) }
    public static var blue: SColor { return SColor(key: "blue", value: "Blue", additional: NSColor.blue) }
    public static var secondBlue: SColor { return SColor(key: "secondBlue", value: "Second blue", additional: NSColor.systemBlue) }
    public static var yellow: SColor { return SColor(key: "yellow", value: "Yellow", additional: NSColor.yellow) }
    public static var secondYellow: SColor { return SColor(key: "secondYellow", value: "Second yellow", additional: NSColor.systemYellow) }
    public static var orange: SColor { return SColor(key: "orange", value: "Orange", additional: NSColor.orange) }
    public static var secondOrange: SColor { return SColor(key: "secondOrange", value: "Second orange", additional: NSColor.systemOrange) }
    public static var purple: SColor { return SColor(key: "purple", value: "Purple", additional: NSColor.purple) }
    public static var secondPurple: SColor { return SColor(key: "secondPurple", value: "Second purple", additional: NSColor.systemPurple) }
    public static var brown: SColor { return SColor(key: "brown", value: "Brown", additional: NSColor.brown) }
    public static var secondBrown: SColor { return SColor(key: "secondBrown", value: "Second brown", additional: NSColor.systemBrown) }
    public static var cyan: SColor { return SColor(key: "cyan", value: "Cyan", additional: NSColor.cyan) }
    public static var magenta: SColor { return SColor(key: "magenta", value: "Magenta", additional: NSColor.magenta) }
    public static var pink: SColor { return SColor(key: "pink", value: "Pink", additional: NSColor.systemPink) }
    public static var teal: SColor { return SColor(key: "teal", value: "Teal", additional: NSColor.systemTeal) }
    public static var indigo: SColor {
        if #available(macOS 10.15, *) {
            return SColor(key: "indigo", value: "Indigo", additional: NSColor.systemIndigo)
        } else {
            return SColor(key: "indigo", value: "Indigo", additional: NSColor(red: 75 / 255, green: 0, blue: 130 / 255, alpha: 1))
        }
    }

    public static var allCases: [SColor] {
        return [.utilization, .pressure, .cluster, separator1,
                .systemAccent, .monochrome, separator2,
                .clear, .white, .black, .gray, .secondGray, .darkGray, .lightGray,
                .red, .secondRed, .green, .secondGreen, .blue, .secondBlue, .yellow, .secondYellow,
                .orange, .secondOrange, .purple, .secondPurple, .brown, .secondBrown,
                .cyan, .magenta, .pink, .teal, .indigo]
    }

    public static func fromString(_ key: String, defaultValue: SColor = .systemAccent) -> SColor {
        if let color = SColor.allCases.first(where: { $0.key == key }) {
            return color
        }
        if key.hasPrefix(customPrefix), let color = NSColor(hex: String(key.dropFirst(customPrefix.count))) {
            return SColor.custom(color)
        }
        return defaultValue
    }
}

public typealias colorZones = (orange: Double, red: Double)

public enum RAMPressure: String, Codable {
    case normal
    case warning
    case critical

    public func pressureColor() -> NSColor {
        switch self {
        case .normal:
            return NSColor.systemGreen
        case .warning:
            return NSColor.systemOrange
        case .critical:
            return NSColor.systemRed
        }
    }
}

public var isDarkMode: Bool {
    switch NSAppearance.currentDrawing().name {
    case .darkAqua, .vibrantDark, .accessibilityHighContrastDarkAqua, .accessibilityHighContrastVibrantDark:
        return true
    default:
        return false
    }
}

public enum widget_t: String {
    case unknown = ""
    case label = "label"
    case percentText = "percent_text"
    case countdownText = "countdown_text"
    case twoLineText = "two_line_text"
    case batteryIcon = "battery_icon"
    case verticalBatteryIcon = "vertical_battery_icon"
    case ringIcon = "ring_icon"
    case pieIcon = "pie_icon"

    // Legacy Stats widgets.
    case mini = "mini"
    case batteryDetails = "battery_details"
    case memory = "memory"
    case text = "text"

    public func name() -> String {
        switch self {
        case .label: return localizedString("Scope label widget")
        case .percentText: return localizedString("Percent text widget")
        case .countdownText: return localizedString("Countdown text widget")
        case .twoLineText: return localizedString("Two-line text widget")
        case .batteryIcon: return localizedString("Battery icon widget")
        case .verticalBatteryIcon: return localizedString("Bar chart widget")
        case .ringIcon: return localizedString("Ring icon widget")
        case .pieIcon: return localizedString("Pie icon widget")
        case .mini: return localizedString("Mini widget")
        case .batteryDetails: return localizedString("Battery details widget")
        case .memory: return localizedString("Memory widget")
        case .text: return localizedString("Text widget")
        default: return ""
        }
    }
}
extension widget_t: CaseIterable {}

public protocol widget_p: NSView {
    var widthHandler: (() -> Void)? { get set }
    var onClick: (() -> Void)? { get set }

    func settings() -> NSView
}

open class WidgetWrapper: NSView, widget_p {
    public var type: widget_t
    public var title: String
    public var widthHandler: (() -> Void)? = nil
    public var onClick: (() -> Void)? = nil
    public var shadowSize: CGSize
    internal var queue: DispatchQueue

    public init(_ type: widget_t, title: String, frame: NSRect) {
        self.type = type
        self.title = title
        self.shadowSize = frame.size
        self.queue = DispatchQueue(label: "eu.exelban.Stats.WidgetWrapper.\(type.rawValue).\(title)")

        super.init(frame: frame)
    }

    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func setWidth(_ width: CGFloat) {
        var newWidth = width
        if width == 0 || width == 1 {
            newWidth = self.emptyView()
        }

        guard self.shadowSize.width != newWidth else { return }
        self.shadowSize.width = newWidth

        DispatchQueue.main.async {
            self.setFrameSize(NSSize(width: newWidth, height: self.frame.size.height))
            self.widthHandler?()
        }
    }

    public func emptyView() -> CGFloat {
        let size: CGFloat = 15
        let lineWidth = 1 / (NSScreen.main?.backingScaleFactor ?? 1)
        let offset = lineWidth / 2
        let width: CGFloat = (Constants.Widget.margin.x*2) + size + (lineWidth*2)

        NSColor.textColor.set()

        var circle = NSBezierPath()
        circle = NSBezierPath(ovalIn: CGRect(x: Constants.Widget.margin.x+offset, y: 1+offset, width: size, height: size))
        circle.stroke()
        circle.lineWidth = lineWidth

        let line = NSBezierPath()
        line.move(to: NSPoint(x: 3, y: 3.5))
        line.line(to: NSPoint(x: 13.5, y: 14))
        line.lineWidth = lineWidth
        line.stroke()

        return width
    }

    public func redraw() {
        DispatchQueue.main.async { [weak self] in
            self?.display()
        }
    }

    open func settings() -> NSView { return NSView() }

    open override func mouseDown(with event: NSEvent) {
        if let f = self.onClick {
            f()
            return
        }
        super.mouseDown(with: event)
    }
}

// MARK: - Stats widgets

public class TextWidget: WidgetWrapper {
    private var value: String = ""
    private static let variableRegex = try? NSRegularExpression(pattern: "(\\$[a-zA-Z0-9_]+)(?:\\.([a-zA-Z0-9_]+))?")

    public init(title: String, config: NSDictionary?, preview: Bool = false) {
        super.init(.text, title: title, frame: CGRect(
            x: 0,
            y: Constants.Widget.margin.y,
            width: 30 + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        if preview {
            self.value = "Text"
        }

        self.canDrawConcurrently = true
    }

    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        var value: String = ""
        self.queue.sync {
            value = self.value
        }

        if value.isEmpty {
            self.setWidth(0)
            return
        }

        let valueSize: CGFloat = 12
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let stringAttributes = [
            NSAttributedString.Key.font: NSFont.systemFont(ofSize: valueSize, weight: .regular),
            NSAttributedString.Key.foregroundColor: NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: style
        ]
        let attributedString = NSAttributedString(string: value, attributes: stringAttributes)
        let size = attributedString.boundingRect(
            with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        let width = (size.width+Constants.Widget.margin.x*2).roundedUpToNearestTen()
        let origin: CGPoint = CGPoint(x: Constants.Widget.margin.x, y: ((Constants.Widget.height-valueSize-1)/2))
        let rect = CGRect(x: origin.x, y: origin.y, width: width - (Constants.Widget.margin.x*2), height: valueSize)
        attributedString.draw(with: rect)

        self.setWidth(width)
    }

    public func setValue(_ newValue: String) {
        guard self.value != newValue else { return }
        self.value = newValue
        DispatchQueue.main.async(execute: {
            self.display()
        })
    }

    static public func parseText(_ raw: String) -> [KeyValue_t] {
        var pairs: [KeyValue_t] = []
        guard let regex = TextWidget.variableRegex else { return pairs }
        let matches = regex.matches(in: raw, range: NSRange(raw.startIndex..., in: raw))
        for match in matches {
            if let keyRange = Range(match.range(at: 1), in: raw) {
                let key = String(raw[keyRange])
                let value: String?
                if match.range(at: 2).location != NSNotFound, let valueRange = Range(match.range(at: 2), in: raw) {
                    value = String(raw[valueRange])
                } else {
                    value = nil
                }
                pairs.append(KeyValue_t(key: key, value: value ?? ""))
            }
        }
        return pairs
    }
}

public class Mini: WidgetWrapper {
    private var labelState: Bool = true
    private var colorState: SColor = .monochrome
    private var alignmentState: String = "left"

    private var colors: [SColor] = SColor.allCases

    private var _value: Double = 0
    private var _pressureLevel: RAMPressure = .normal
    private var _colorZones: colorZones = (0.6, 0.8)
    private var _suffix: String = "%"

    private var defaultLabel: String
    private var _label: String

    private var width: CGFloat {
        (self.labelState ? 31 : 36) + (2*Constants.Widget.margin.x)
    }

    private var alignment: NSTextAlignment {
        if let alignmentPair = Alignments.first(where: { $0.key == self.alignmentState }) {
            return alignmentPair.additional as? NSTextAlignment ?? .left
        }
        return .left
    }

    public init(title: String, config: NSDictionary?, preview: Bool = false) {
        var widgetTitle: String = title
        if config != nil {
            var configuration = config!

            if preview {
                if let previewConfig = config!["Preview"] as? NSDictionary {
                    configuration = previewConfig
                    if let value = configuration["Value"] as? String {
                        self._value = Double(value) ?? 0
                    }
                }
            }

            if let titleFromConfig = configuration["Title"] as? String {
                widgetTitle = titleFromConfig
            }
            if let label = configuration["Label"] as? Bool {
                self.labelState = label
            }
            if let unsupportedColors = configuration["Unsupported colors"] as? [String] {
                self.colors = self.colors.filter{ !unsupportedColors.contains($0.key) }
            }
            if let color = configuration["Color"] as? String {
                if let defaultColor = colors.first(where: { "\($0.self)" == color }) {
                    self.colorState = defaultColor
                }
            }
        }

        self.defaultLabel = widgetTitle
        self._label = widgetTitle
        super.init(.mini, title: widgetTitle, frame: CGRect(
            x: 0,
            y: Constants.Widget.margin.y,
            width: Constants.Widget.width + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true

        if !preview {
            self.colorState = SColor.fromString(Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_color", defaultValue: self.colorState.key))
            self.labelState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_label", defaultValue: self.labelState)
            self.alignmentState = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_alignment", defaultValue: self.alignmentState)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        var value: Double = 0
        var pressureLevel: RAMPressure = .normal
        var colorZones: colorZones = (0.6, 0.8)
        var label: String = ""
        var suffix: String = ""
        self.queue.sync {
            value = self._value
            pressureLevel = self._pressureLevel
            colorZones = self._colorZones
            label = self._label
            suffix = self._suffix
        }

        let valueSize: CGFloat = self.labelState ? 12 : 14
        var origin: CGPoint = CGPoint(x: Constants.Widget.margin.x, y: (Constants.Widget.height-valueSize)/2)
        let style = NSMutableParagraphStyle()
        style.alignment = self.labelState ? self.alignment : .center

        if self.labelState {
            let style = NSMutableParagraphStyle()
            style.alignment = self.alignment

            let stringAttributes = [
                NSAttributedString.Key.font: NSFont.systemFont(ofSize: 7, weight: .light),
                NSAttributedString.Key.foregroundColor: isDarkMode ? NSColor.white : NSColor.textColor,
                NSAttributedString.Key.paragraphStyle: style
            ]
            let rect = CGRect(x: origin.x, y: 12, width: self.width - (Constants.Widget.margin.x*2), height: 7)
            let str = NSAttributedString.init(string: label, attributes: stringAttributes)
            str.draw(with: rect)

            origin.y = 1
        }

        var color: NSColor = .controlAccentColor
        switch self.colorState {
        case .systemAccent: color = .controlAccentColor
        case .utilization: color = value.usageColor(zones: colorZones, reversed: self.title == "BAT")
        case .pressure: color = pressureLevel.pressureColor()
        case .monochrome: color = (isDarkMode ? NSColor.white : NSColor.black)
        default: color = self.colorState.additional as? NSColor ?? .controlAccentColor
        }

        let stringAttributes = [
            NSAttributedString.Key.font: NSFont.systemFont(ofSize: valueSize, weight: .regular),
            NSAttributedString.Key.foregroundColor: color,
            NSAttributedString.Key.paragraphStyle: style
        ]
        let rect = CGRect(x: origin.x, y: origin.y, width: self.width - (Constants.Widget.margin.x*2), height: valueSize+1)
        let str = NSAttributedString.init(string: "\(Int(value.rounded(toPlaces: 2) * 100))\(suffix)", attributes: stringAttributes)
        str.draw(with: rect)

        self.setWidth(width)
    }

    public func setValue(_ newValue: Double) {
        guard self._value != newValue else { return }
        self._value = newValue
        DispatchQueue.main.async(execute: {
            self.display()
        })
    }

    public func setPressure(_ newPressureLevel: RAMPressure) {
        guard self._pressureLevel != newPressureLevel else { return }
        self._pressureLevel = newPressureLevel
        DispatchQueue.main.async(execute: {
            self.needsDisplay = true
        })
    }

    public func setTitle(_ newTitle: String?) {
        var title = self.defaultLabel
        if let new = newTitle {
            title = new
        }
        guard self._label != title else { return }
        self._label = title
        DispatchQueue.main.async(execute: {
            self.needsDisplay = true
        })
    }

    public func setColorZones(_ newColorZones: colorZones) {
        guard self._colorZones != newColorZones else { return }
        self._colorZones = newColorZones
        DispatchQueue.main.async(execute: {
            self.display()
        })
    }

    public func setSuffix(_ newSuffix: String) {
        guard self._suffix != newSuffix else { return }
        self._suffix = newSuffix
        DispatchQueue.main.async(execute: {
            self.display()
        })
    }

    // MARK: - Settings

    public override func settings() -> NSView {
        let view = SettingsContainerView()

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Label"), component: switchView(
                action: #selector(self.toggleLabel),
                state: self.labelState
            )),
            PreferencesRow(localizedString("Color"), component: colorSelectView(
                action: #selector(self.toggleColor),
                items: self.colors,
                selected: self.colorState.key
            )),
            PreferencesRow(localizedString("Alignment"), component: selectView(
                action: #selector(self.toggleAlignment),
                items: Alignments,
                selected: self.alignmentState
            ))
        ]))

        return view
    }

    @objc private func toggleColor(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        self.colorState = SColor.fromString(key, defaultValue: self.colorState)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_color", value: self.colorState.key)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleLabel(_ sender: NSControl) {
        self.labelState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_label", value: self.labelState)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleAlignment(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        if let newAlignment = Alignments.first(where: { $0.key == key }) {
            self.alignmentState = newAlignment.key
        }
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_alignment", value: key)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

public class MemoryWidget: WidgetWrapper {
    private var orderReversedState: Bool = false
    private var value: (String, String) = ("0", "0")
    private var percentage: Double = 0
    private var pressureLevel: RAMPressure = .normal
    private var symbolsState: Bool = true
    private var colorState: SColor = .monochrome

    private let width: CGFloat = 50

    public init(title: String, config: NSDictionary?, preview: Bool = false) {
        if config != nil {
            var configuration = config!

            if preview {
                if let previewConfig = config!["Preview"] as? NSDictionary {
                    configuration = previewConfig
                    if let value = configuration["Value"] as? String {
                        let values = value.split(separator: ",").map{ (String($0) ) }
                        if values.count == 2 {
                            self.value.0 = values[0]
                            self.value.1 = values[1]
                        }
                    }
                }
            }
        }

        super.init(.memory, title: title, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: self.width + (Constants.Widget.margin.x*2),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true

        if !preview {
            self.orderReversedState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_orderReversed", defaultValue: self.orderReversedState)
            self.symbolsState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_symbols", defaultValue: self.symbolsState)
            self.colorState = SColor.fromString(Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_color", defaultValue: self.colorState.key))
        }

        if preview {
            self.orderReversedState = false
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let letterWidth: CGFloat = 8
        let rowHeight: CGFloat = self.frame.height / 2
        var width: CGFloat = self.width
        var x: CGFloat = 0

        let freeY: CGFloat = !self.orderReversedState ? rowHeight+1 : 1
        let usedY: CGFloat = !self.orderReversedState ? 1 : rowHeight+1

        let style = NSMutableParagraphStyle()
        style.alignment = .right
        var attributes = [
            NSAttributedString.Key.font: NSFont.systemFont(ofSize: 9, weight: .light),
            NSAttributedString.Key.foregroundColor: NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: style
        ]

        if self.symbolsState {
            var rect = CGRect(x: Constants.Widget.margin.x, y: freeY, width: letterWidth, height: rowHeight)
            var str = NSAttributedString.init(string: "F:", attributes: attributes)
            str.draw(with: rect)

            rect = CGRect(x: Constants.Widget.margin.x, y: usedY, width: letterWidth, height: rowHeight)
            str = NSAttributedString.init(string: "U:", attributes: attributes)
            str.draw(with: rect)

            x = letterWidth + Constants.Widget.spacing*2
            width += x
        }

        var freeColor: NSColor = .controlAccentColor
        var usedColor: NSColor = .controlAccentColor
        switch self.colorState {
        case .systemAccent:
            freeColor = .controlAccentColor
            usedColor = .controlAccentColor
        case .utilization:
            freeColor = (1 - self.percentage).usageColor()
            usedColor = self.percentage.usageColor()
        case .pressure:
            usedColor = self.pressureLevel.pressureColor()
            freeColor = self.pressureLevel.pressureColor()
        case .monochrome:
            freeColor = (isDarkMode ? NSColor.white : NSColor.black)
            usedColor = (isDarkMode ? NSColor.white : NSColor.black)
        default:
            freeColor = self.colorState.additional as? NSColor ?? .controlAccentColor
            usedColor = self.colorState.additional as? NSColor ?? .controlAccentColor
        }

        attributes[NSAttributedString.Key.foregroundColor] = freeColor
        var rect = CGRect(x: x, y: freeY, width: width - x, height: rowHeight)
        var str = NSAttributedString.init(string: self.value.0, attributes: attributes)
        str.draw(with: rect)

        attributes[NSAttributedString.Key.foregroundColor] = usedColor
        rect = CGRect(x: x, y: usedY, width: width - x, height: rowHeight)
        str = NSAttributedString.init(string: self.value.1, attributes: attributes)
        str.draw(with: rect)

        self.setWidth(width + (Constants.Widget.margin.x*2))
    }

    public func setValue(_ value: (String, String), usedPercentage: Double) {
        self.value = value
        self.percentage = usedPercentage

        DispatchQueue.main.async(execute: {
            self.display()
        })
    }

    public func setPressure(_ newPressureLevel: RAMPressure) {
        guard self.pressureLevel != newPressureLevel else { return }
        self.pressureLevel = newPressureLevel
        DispatchQueue.main.async(execute: {
            self.display()
        })
    }

    public override func settings() -> NSView {
        let view = SettingsContainerView()

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Color"), component: colorSelectView(
                action: #selector(self.toggleColor),
                items: SColor.allCases.filter({ $0 != .cluster }),
                selected: self.colorState.key
            )),
            PreferencesRow(localizedString("Show symbols"), component: switchView(
                action: #selector(self.toggleSymbols),
                state: self.symbolsState
            )),
            PreferencesRow(localizedString("Reverse order"), component: switchView(
                action: #selector(self.toggleOrder),
                state: self.orderReversedState
            ))
        ]))

        return view
    }

    @objc private func toggleOrder(_ sender: NSControl) {
        self.orderReversedState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_orderReversed", value: self.orderReversedState)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleSymbols(_ sender: NSControl) {
        self.symbolsState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_symbols", value: self.symbolsState)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleColor(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        self.colorState = SColor.fromString(key, defaultValue: self.colorState)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_color", value: self.colorState.key)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

public class BatteryDetailsWidget: WidgetWrapper {
    private var mode: String = "percentage"
    private var timeFormat: String = "short"

    private var percentage: Double? = nil
    private var time: Int = 0

    public init(title: String, preview: Bool = false) {
        super.init(.batteryDetails, title: title, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: 20 + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true

        if preview {
            self.percentage = 0.72
            self.time = 415
            self.mode = "percentageAndTime"
        } else {
            self.mode = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_mode", defaultValue: self.mode)
            self.timeFormat = Store.shared.string(key: "\(self.title)_timeFormat", defaultValue: self.timeFormat)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        var width: CGFloat = Constants.Widget.margin.x*2
        let x: CGFloat = Constants.Widget.margin.x
        let isShortTimeFormat: Bool = self.timeFormat == "short"

        switch self.mode {
        case "percentage":
            var value = CodexQuotaDisplayText.missingValue
            if let percentage = self.percentage {
                value = "\(Int((percentage.rounded(toPlaces: 2)) * 100))%"
            }
            width = self.drawOneRow(value: value, x: x).rounded(.up)
        case "time":
            width = self.drawOneRow(
                value: Double(self.time*60).printSecondsToHoursMinutesSeconds(short: isShortTimeFormat),
                x: x
            ).rounded(.up)
        case "percentageAndTime":
            var value = CodexQuotaDisplayText.missingValue
            if let percentage = self.percentage {
                value = "\(Int((percentage.rounded(toPlaces: 2)) * 100))%"
            }
            if self.time > 0 {
                width = self.drawTwoRows(
                    first: value,
                    second: Double(self.time*60).printSecondsToHoursMinutesSeconds(short: isShortTimeFormat),
                    x: x
                ).rounded(.up)
            } else {
                width = self.drawOneRow(value: value, x: x).rounded(.up)
            }
        case "timeAndPercentage":
            var value = CodexQuotaDisplayText.missingValue
            if let percentage = self.percentage {
                value = "\(Int((percentage.rounded(toPlaces: 2)) * 100))%"
            }
            if self.time > 0 {
                width = self.drawTwoRows(
                    first: Double(self.time*60).printSecondsToHoursMinutesSeconds(short: isShortTimeFormat),
                    second: value,
                    x: x
                ).rounded(.up)
            } else {
                width = self.drawOneRow(value: value, x: x).rounded(.up)
            }
        default: break
        }

        self.setWidth(width)
    }

    private func drawOneRow(value: String, x: CGFloat) -> CGFloat {
        let attributes = [
            NSAttributedString.Key.font: NSFont.systemFont(ofSize: 12, weight: .regular),
            NSAttributedString.Key.foregroundColor: isDarkMode ? NSColor.white : NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: NSMutableParagraphStyle()
        ]

        let rowWidth = value.widthOfString(usingFont: .systemFont(ofSize: 12, weight: .regular))
        let rect = CGRect(x: x, y: (Constants.Widget.height-12)/2, width: rowWidth, height: 12)
        let str = NSAttributedString.init(string: value, attributes: attributes)
        str.draw(with: rect)

        return rowWidth
    }

    private func drawTwoRows(first: String, second: String, x: CGFloat) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attributes = [
            NSAttributedString.Key.font: NSFont.systemFont(ofSize: 9, weight: .regular),
            NSAttributedString.Key.foregroundColor: NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: style
        ]
        let rowHeight: CGFloat = self.frame.height / 2

        let rowWidth = max(
            first.widthOfString(usingFont: .systemFont(ofSize: 9, weight: .regular)),
            second.widthOfString(usingFont: .systemFont(ofSize: 9, weight: .regular))
        )

        var str = NSAttributedString.init(string: first, attributes: attributes)
        str.draw(with: CGRect(x: x, y: rowHeight+1, width: rowWidth, height: rowHeight))

        str = NSAttributedString.init(string: second, attributes: attributes)
        str.draw(with: CGRect(x: x, y: 1, width: rowWidth, height: rowHeight))

        return rowWidth
    }

    public func setValue(percentage: Double? = nil, time: Int? = nil) {
        var updated: Bool = false
        let timeFormat: String = Store.shared.string(key: "\(self.title)_timeFormat", defaultValue: self.timeFormat)

        if self.percentage != percentage {
            self.percentage = percentage
            updated = true
        }
        if let time = time, self.time != time {
            self.time = time
            updated = true
        }
        if self.timeFormat != timeFormat {
            self.timeFormat = timeFormat
            updated = true
        }

        if updated {
            self.needsDisplay = true
            DispatchQueue.main.async(execute: {
                self.display()
            })
        }
    }

    // MARK: - Settings

    public override func settings() -> NSView {
        let view = SettingsContainerView()

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Details"), component: selectView(
                action: #selector(self.toggleMode),
                items: BatteryInfo,
                selected: self.mode
            ))
        ]))

        return view
    }

    @objc private func toggleMode(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        self.mode = key
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_mode", value: key)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

public class Label: WidgetWrapper {
    private var label: String

    internal init(title: String, config: NSDictionary) {
        let configuredLabel = (config["Title"] as? String) ?? title
        self.label = configuredLabel
        let characters = Self.characters(from: configuredLabel)
        let contentWidth = Self.contentWidth(for: characters)

        super.init(.label, title: title, frame: CGRect(
            x: 0,
            y: 0,
            width: contentWidth + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height
        ))

        self.canDrawConcurrently = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let characters = Self.characters(from: self.label)
        let contentWidth = Self.contentWidth(for: characters)
        let drawableHeight = max(1, self.frame.height - (2 * Constants.Widget.margin.y))
        let size: CGSize = CGSize(width: contentWidth, height: drawableHeight / CGFloat(max(characters.count, 1)))
        var margin: CGPoint = CGPoint(x: Constants.Widget.margin.x, y: Constants.Widget.margin.y + 1)
        let style = NSMutableParagraphStyle()
        style.alignment = .center

        let stringAttributes = [
            NSAttributedString.Key.font: Self.font,
            NSAttributedString.Key.foregroundColor: NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: style
        ]

        setWidth(contentWidth.rounded(.up) + (2*Constants.Widget.margin.x))
        for char in characters.reversed() {
            let rect = CGRect(x: margin.x, y: margin.y, width: size.width, height: size.height)
            let str = NSAttributedString.init(string: "\(char)", attributes: stringAttributes)
            str.draw(with: rect)
            margin.y += size.height
        }
    }

    private static let font = NSFont.systemFont(ofSize: 9, weight: .regular)

    private static func characters(from label: String) -> String {
        String(label.prefix(2)).uppercased()
    }

    private static func contentWidth(for characters: String) -> CGFloat {
        max(
            6,
            characters.map { String($0).widthOfString(usingFont: Self.font) }.max() ?? 6
        ).rounded(.up)
    }
}

private enum CodexQuotaWidgetFormatter {
    static func text(
        for item: String,
        module: MenuBarDisplayModuleRender,
        percentMode: String,
        timeFormat: String
    ) -> String {
        switch item {
        case "percent":
            return percentText(module: module, mode: percentMode)
        case "countdown":
            return countdownText(module: module, format: timeFormat)
        case "resetdate":
            return resetDateText(module: module)
        default:
            return ""
        }
    }

    static func percentText(module: MenuBarDisplayModuleRender, mode: String) -> String {
        guard mode == "used" else {
            return module.percentText
        }
        guard let percentage = module.percentage else {
            return module.percentText
        }
        let used = max(0, min(1, 1 - percentage))
        return "\(Int((used.rounded(toPlaces: 2)) * 100))%"
    }

    static func percentage(module: MenuBarDisplayModuleRender, mode: String) -> Double? {
        guard let percentage = module.percentage else {
            return nil
        }
        if mode == "used" {
            return max(0, min(1, 1 - percentage))
        }
        return max(0, min(1, percentage))
    }

    static func countdownText(module: MenuBarDisplayModuleRender, format: String) -> String {
        guard let resetMinutes = module.resetMinutes else {
            return CodexQuotaDisplayText.missingValue
        }
        if module.id == .weekly {
            return weekDurationText(minutes: resetMinutes)
        }
        return Double(resetMinutes*60).printSecondsToHoursMinutesSeconds(short: format == "short")
    }

    private static func weekDurationText(minutes: Int) -> String {
        let minutes = max(0, minutes)
        let hours = minutes / 60
        let days = hours / 24
        let remainingHours = hours % 24
        let remainingMinutes = minutes % 60

        if days > 0 {
            return remainingHours > 0 ? "\(days)D\(remainingHours)H" : "\(days)D"
        }
        if hours > 0 {
            return remainingMinutes > 0 ? "\(hours)H\(remainingMinutes)M" : "\(hours)H"
        }
        return "\(max(1, remainingMinutes))M"
    }

    static func resetDateText(module: MenuBarDisplayModuleRender) -> String {
        guard let resetDate = module.resetDate else {
            return CodexQuotaDisplayText.missingValue
        }
        if module.id == .weekly || !Calendar.current.isDateInToday(resetDate) {
            return formatted(resetDate, dateFormat: "MM/dd")
        }
        return formatted(resetDate, dateFormat: "HH:mm")
    }

    private static func formatted(_ date: Date, dateFormat: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = dateFormat
        return formatter.string(from: date)
    }

    static func color(_ colorState: SColor, value: Double? = nil, reversed: Bool = true) -> NSColor {
        switch colorState {
        case .systemAccent:
            return .controlAccentColor
        case .utilization:
            return (value ?? 0.5).usageColor(reversed: reversed)
        case .monochrome:
            return isDarkMode ? .white : .black
        default:
            return colorState.additional as? NSColor ?? .controlAccentColor
        }
    }
}

final class QuotaSingleLineTextWidget: WidgetWrapper {
    private let item: String
    private var value: String = CodexQuotaDisplayText.missingValue
    private var percentModeState: String = "remaining"
    private var timeFormatState: String = "short"
    private var currentModule: MenuBarDisplayModuleRender?

    init(type: widget_t, title: String, item: String, preview: Bool = false) {
        self.item = item
        super.init(type, title: title, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: 20 + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true

        if preview {
            self.value = item == "countdown" ? "1:24" : "72%"
        } else {
            self.percentModeState = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_percentMode", defaultValue: self.percentModeState)
            self.timeFormatState = Store.shared.string(key: "\(self.title)_timeFormat", defaultValue: self.timeFormatState)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard !value.isEmpty else {
            setWidth(0)
            return
        }

        let font = NSFont.systemFont(ofSize: 12, weight: .regular)
        let attributes = [
            NSAttributedString.Key.font: font,
            NSAttributedString.Key.foregroundColor: isDarkMode ? NSColor.white : NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: NSMutableParagraphStyle()
        ]
        let rowWidth = value.widthOfString(usingFont: font)
        let rect = CGRect(x: Constants.Widget.margin.x, y: (Constants.Widget.height-12)/2, width: rowWidth, height: 12)
        let str = NSAttributedString.init(string: value, attributes: attributes)
        str.draw(with: rect)
        setWidth(rowWidth.rounded(.up))
    }

    func setModule(_ module: MenuBarDisplayModuleRender) {
        currentModule = module
        let nextValue = CodexQuotaWidgetFormatter.text(
            for: item,
            module: module,
            percentMode: percentModeState,
            timeFormat: timeFormatState
        )
        guard value != nextValue else { return }
        value = nextValue
        DispatchQueue.main.async {
            self.display()
        }
    }

    public override func settings() -> NSView {
        let view = SettingsContainerView()
        var rows: [NSView] = []

        if item == "percent" {
            rows.append(PreferencesRow(localizedString("Value"), component: selectView(
                action: #selector(self.togglePercentMode),
                items: QuotaPercentModes,
                selected: self.percentModeState
            )))
        }
        if item == "countdown" {
            rows.append(PreferencesRow(localizedString("Format"), component: selectView(
                action: #selector(self.toggleTimeFormat),
                items: QuotaTimeFormats,
                selected: self.timeFormatState
            )))
        }

        view.addArrangedSubview(PreferencesSection(rows))
        return view
    }

    @objc private func togglePercentMode(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        percentModeState = key
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_percentMode", value: key)
        redrawCurrentModule()
    }

    @objc private func toggleTimeFormat(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        timeFormatState = key
        Store.shared.set(key: "\(self.title)_timeFormat", value: key)
        redrawCurrentModule()
    }

    private func redrawCurrentModule() {
        if let currentModule {
            setModule(currentModule)
        } else {
            display()
        }
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

final class QuotaTwoLineTextWidget: WidgetWrapper {
    private var firstLineState: String = "percent"
    private var secondLineState: String = "countdown"
    private var percentModeState: String = "remaining"
    private var timeFormatState: String = "short"
    private var firstLine: String = "72%"
    private var secondLine: String = "1:24"
    private var currentModule: MenuBarDisplayModuleRender?

    init(title: String, preview: Bool = false) {
        super.init(.twoLineText, title: title, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: 20 + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true

        if !preview {
            self.firstLineState = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_firstLine", defaultValue: self.firstLineState)
            self.secondLineState = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_secondLine", defaultValue: self.secondLineState)
            self.percentModeState = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_percentMode", defaultValue: self.percentModeState)
            self.timeFormatState = Store.shared.string(key: "\(self.title)_timeFormat", defaultValue: self.timeFormatState)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let lines = [firstLine, secondLine].filter { !$0.isEmpty }
        guard !lines.isEmpty else {
            setWidth(0)
            return
        }

        if lines.count == 1 {
            drawOneLine(lines[0])
            return
        }

        let font = NSFont.systemFont(ofSize: 9, weight: .regular)
        let rowHeight = self.frame.height / 2
        let style = NSMutableParagraphStyle()
        style.alignment = .left
        let attributes = [
            NSAttributedString.Key.font: font,
            NSAttributedString.Key.foregroundColor: NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: style
        ]

        let width = max(
            lines[0].widthOfString(usingFont: font),
            lines[1].widthOfString(usingFont: font)
        )

        var str = NSAttributedString.init(string: lines[0], attributes: attributes)
        str.draw(with: CGRect(
            x: Constants.Widget.margin.x,
            y: rowHeight+1,
            width: width,
            height: rowHeight
        ))

        str = NSAttributedString.init(string: lines[1], attributes: attributes)
        str.draw(with: CGRect(
            x: Constants.Widget.margin.x,
            y: 1,
            width: width,
            height: rowHeight
        ))
        setWidth(width.rounded(.up))
    }

    func setModule(_ module: MenuBarDisplayModuleRender) {
        currentModule = module
        var nextFirstLine = CodexQuotaWidgetFormatter.text(
            for: firstLineState,
            module: module,
            percentMode: percentModeState,
            timeFormat: timeFormatState
        )
        var nextSecondLine = CodexQuotaWidgetFormatter.text(
            for: secondLineState,
            module: module,
            percentMode: percentModeState,
            timeFormat: timeFormatState
        )

        if (module.resetMinutes ?? 0) <= 0 {
            if firstLineState == "percent", secondLineState == "countdown" {
                nextSecondLine = ""
            } else if firstLineState == "countdown", secondLineState == "percent" {
                nextFirstLine = nextSecondLine
                nextSecondLine = ""
            }
        }

        guard firstLine != nextFirstLine || secondLine != nextSecondLine else { return }
        firstLine = nextFirstLine
        secondLine = nextSecondLine
        DispatchQueue.main.async {
            self.display()
        }
    }

    public override func settings() -> NSView {
        let view = SettingsContainerView()

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("First line"), component: selectView(
                action: #selector(self.toggleFirstLine),
                items: QuotaTextLineItems,
                selected: self.firstLineState
            )),
            PreferencesRow(localizedString("Second line"), component: selectView(
                action: #selector(self.toggleSecondLine),
                items: QuotaTextLineItems,
                selected: self.secondLineState
            )),
            PreferencesRow(localizedString("Percentage"), component: selectView(
                action: #selector(self.togglePercentMode),
                items: QuotaPercentModes,
                selected: self.percentModeState
            )),
            PreferencesRow(localizedString("Countdown"), component: selectView(
                action: #selector(self.toggleTimeFormat),
                items: QuotaTimeFormats,
                selected: self.timeFormatState
            ))
        ]))

        return view
    }

    private func drawOneLine(_ value: String) {
        let font = NSFont.systemFont(ofSize: 12, weight: .regular)
        let attributes = [
            NSAttributedString.Key.font: font,
            NSAttributedString.Key.foregroundColor: isDarkMode ? NSColor.white : NSColor.textColor,
            NSAttributedString.Key.paragraphStyle: NSMutableParagraphStyle()
        ]
        let rowWidth = value.widthOfString(usingFont: font)
        let rect = CGRect(x: Constants.Widget.margin.x, y: (Constants.Widget.height-12)/2, width: rowWidth, height: 12)
        let str = NSAttributedString.init(string: value, attributes: attributes)
        str.draw(with: rect)
        setWidth(rowWidth.rounded(.up))
    }

    @objc private func toggleFirstLine(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        firstLineState = key
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_firstLine", value: key)
        redrawCurrentModule()
    }

    @objc private func toggleSecondLine(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        secondLineState = key
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_secondLine", value: key)
        redrawCurrentModule()
    }

    @objc private func togglePercentMode(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        percentModeState = key
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_percentMode", value: key)
        redrawCurrentModule()
    }

    @objc private func toggleTimeFormat(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        timeFormatState = key
        Store.shared.set(key: "\(self.title)_timeFormat", value: key)
        redrawCurrentModule()
    }

    private func redrawCurrentModule() {
        if let currentModule {
            setModule(currentModule)
        } else {
            display()
        }
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

final class QuotaBatteryIconWidget: WidgetWrapper {
    private var colorState: Bool = false
    private var xlSizeState: Bool = false
    private var barLabelState: Bool = false
    private var barBoxState: Bool = true
    private var barFrameState: Bool = false
    private var barColorState: SColor = .systemAccent
    private var barBoxSettingsView: NSSwitch?
    private var barFrameSettingsView: NSSwitch?
    private var barLabelCharts: [NSAttributedString] = []
    private var percentage: Double?
    private var currentModule: MenuBarDisplayModuleRender?

    init(type: widget_t = .batteryIcon, title: String, preview: Bool = false) {
        let initialWidth: CGFloat = type == .verticalBatteryIcon ? 10 : 30
        super.init(type, title: title, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: initialWidth + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true

        if preview {
            self.percentage = 0.72
            self.colorState = false
        } else {
            if type == .verticalBatteryIcon {
                self.barLabelState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_label", defaultValue: self.barLabelState)
                self.barBoxState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_box", defaultValue: self.barBoxState)
                self.barFrameState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_frame", defaultValue: self.barFrameState)
                self.barColorState = SColor.fromString(Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_color", defaultValue: self.barColorState.key))
            } else {
                self.colorState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_color", defaultValue: self.colorState)
                self.xlSizeState = Store.shared.bool(key: "\(self.title)_\(self.type.rawValue)_xlSize", defaultValue: self.xlSizeState)
            }
        }

        if type == .verticalBatteryIcon {
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 7, weight: .regular),
                .foregroundColor: NSColor.textColor,
                .paragraphStyle: style
            ]
            for char in String(self.title.prefix(3)).uppercased().reversed() {
                self.barLabelCharts.append(NSAttributedString(string: "\(char)", attributes: attributes))
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        if type == .verticalBatteryIcon {
            drawBarChart()
            return
        }

        var width: CGFloat = 0
        var x: CGFloat = 0
        let batterySize: CGSize = self.xlSizeState ? CGSize(width: 26, height: 14) : CGSize(width: 22, height: 12)
        let borderWidth: CGFloat = 1
        let batteryRadius: CGFloat = self.xlSizeState ? 3 : 2
        let offset: CGFloat = 0.5

        width += batterySize.width + borderWidth*2
        if x != 0 {
            width += Constants.Widget.spacing
            x += Constants.Widget.spacing
        }

        let batteryFrame = NSBezierPath(roundedRect: NSRect(
            x: x + borderWidth + offset,
            y: ((self.frame.size.height - batterySize.height)/2) + offset,
            width: batterySize.width - borderWidth,
            height: batterySize.height - borderWidth
        ), xRadius: batteryRadius, yRadius: batteryRadius)

        NSColor.textColor.withAlphaComponent(0.5).set()
        batteryFrame.lineWidth = borderWidth
        batteryFrame.stroke()

        let bPX: CGFloat = batteryFrame.bounds.origin.x + batteryFrame.bounds.width + 1
        let bPY: CGFloat = batteryFrame.bounds.origin.y + batteryFrame.bounds.height/2 - 2
        let bPr: CGFloat = 1
        let bPRect = NSRect(x: bPX, y: bPY, width: 2, height: 4)
        let batteryPoint = NSBezierPath()
        batteryPoint.move(to: CGPoint(x: bPRect.minX, y: bPRect.minY))
        batteryPoint.line(to: CGPoint(x: bPRect.maxX - bPr, y: bPRect.minY))
        batteryPoint.appendArc(withCenter: CGPoint(x: bPRect.maxX - bPr, y: bPRect.minY + bPr), radius: bPr, startAngle: -90, endAngle: 0)
        batteryPoint.line(to: CGPoint(x: bPRect.maxX, y: bPRect.maxY - bPr))
        batteryPoint.appendArc(withCenter: CGPoint(x: bPRect.maxX - bPr, y: bPRect.maxY - bPr), radius: bPr, startAngle: 0, endAngle: 90)
        batteryPoint.line(to: CGPoint(x: bPRect.minX, y: bPRect.maxY))
        batteryPoint.close()
        batteryPoint.fill()
        width += 2

        if let percentage {
            let maxWidth = batterySize.width - offset*2 - borderWidth*2 - 1
            let innerWidth: CGFloat = max(1, maxWidth * CGFloat(percentage))
            let innerOffset: CGFloat = -offset + borderWidth + 1
            let innerRadius: CGFloat = self.xlSizeState ? 2 : 1
            let color = percentage.batteryColor(color: self.colorState)

            let inner = NSBezierPath(roundedRect: NSRect(
                x: batteryFrame.bounds.origin.x + innerOffset,
                y: batteryFrame.bounds.origin.y + innerOffset,
                width: innerWidth,
                height: batterySize.height - offset*2 - borderWidth*2 - 1
            ), xRadius: innerRadius, yRadius: innerRadius)

            color.set()
            inner.fill()
        } else {
            let attributes = [
                NSAttributedString.Key.font: NSFont.systemFont(ofSize: 11, weight: .regular),
                NSAttributedString.Key.foregroundColor: isDarkMode ? NSColor.white : NSColor.textColor,
                NSAttributedString.Key.paragraphStyle: NSMutableParagraphStyle()
            ]

            let batteryCenter: CGPoint = CGPoint(
                x: batteryFrame.bounds.origin.x + (batteryFrame.bounds.width/2),
                y: batteryFrame.bounds.origin.y + (batteryFrame.bounds.height/2)
            )

            let rect = CGRect(x: batteryCenter.x-3, y: batteryCenter.y-4, width: 8, height: 12)
            NSAttributedString.init(string: "?", attributes: attributes).draw(with: rect)
        }

        self.setWidth(width)
    }

    private func drawBarChart() {
        let value = max(0, min(1, percentage ?? 0))
        var width: CGFloat = Constants.Widget.margin.x*2
        var x: CGFloat = 0
        let lineWidth = 1 / (NSScreen.main?.backingScaleFactor ?? 1)
        let offset = lineWidth / 2

        width += 10 + (offset*2)

        if barLabelState {
            let letterHeight = frame.height / 3
            let letterWidth: CGFloat = 6

            var yMargin: CGFloat = 0
            for char in barLabelCharts {
                char.draw(with: CGRect(x: x, y: yMargin, width: letterWidth, height: letterHeight))
                yMargin += letterHeight
            }

            width += letterWidth + Constants.Widget.spacing
            x = letterWidth + Constants.Widget.spacing
        }

        let box = NSBezierPath(roundedRect: NSRect(
            x: x + offset,
            y: offset,
            width: width - x - (offset*2) - (Constants.Widget.margin.x*2),
            height: frame.size.height - (offset*2)
        ), xRadius: 2, yRadius: 2)

        if barBoxState {
            (isDarkMode ? NSColor.white : NSColor.black).set()
            box.stroke()
            box.fill()
        }

        let partition = NSBezierPath(rect: NSRect(
            x: x + offset,
            y: offset,
            width: box.bounds.width,
            height: box.bounds.height * CGFloat(value)
        ))
        switch barColorState {
        case .systemAccent:
            NSColor.controlAccentColor.set()
        case .utilization:
            value.usageColor(reversed: true).set()
        case .monochrome:
            if barBoxState {
                (isDarkMode ? NSColor.black : NSColor.white).set()
            } else {
                (isDarkMode ? NSColor.white : NSColor.black).set()
            }
        default:
            (barColorState.additional as? NSColor ?? .controlAccentColor).set()
        }
        partition.fill()

        if barBoxState || barFrameState {
            (isDarkMode ? NSColor.white : NSColor.black).set()
            box.lineWidth = lineWidth
            box.stroke()
        }

        setWidth(width)
    }

    func setModule(_ module: MenuBarDisplayModuleRender) {
        currentModule = module
        let nextValue = module.percentage
        guard percentage != nextValue else { return }
        percentage = nextValue
        DispatchQueue.main.async {
            self.display()
        }
    }

    public override func settings() -> NSView {
        if type == .verticalBatteryIcon {
            return barChartSettings()
        }

        let view = SettingsContainerView()

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Colorize"), component: switchView(
                action: #selector(self.toggleColor),
                state: self.colorState
            )),
            PreferencesRow(localizedString("XL size"), component: switchView(
                action: #selector(self.toggleXLSize),
                state: self.xlSizeState
            ))
        ]))

        return view
    }

    private func barChartSettings() -> NSView {
        let view = SettingsContainerView()
        let box = switchView(
            action: #selector(self.toggleBarBox),
            state: self.barBoxState
        ) as? NSSwitch
        self.barBoxSettingsView = box
        let frame = switchView(
            action: #selector(self.toggleBarFrame),
            state: self.barFrameState
        ) as? NSSwitch
        self.barFrameSettingsView = frame

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Label"), component: switchView(
                action: #selector(self.toggleBarLabel),
                state: self.barLabelState
            )),
            PreferencesRow(localizedString("Color"), component: colorSelectView(
                action: #selector(self.toggleBarColor),
                items: SColor.allCases,
                selected: self.barColorState.key
            )),
            PreferencesRow(localizedString("Box"), component: box ?? switchView(
                action: #selector(self.toggleBarBox),
                state: self.barBoxState
            )),
            PreferencesRow(localizedString("Frame"), component: frame ?? switchView(
                action: #selector(self.toggleBarFrame),
                state: self.barFrameState
            ))
        ]))

        return view
    }

    @objc private func toggleColor(_ sender: NSControl) {
        self.colorState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_color", value: self.colorState)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleXLSize(_ sender: NSControl) {
        self.xlSizeState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_xlSize", value: self.xlSizeState)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleBarLabel(_ sender: NSControl) {
        self.barLabelState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_label", value: self.barLabelState)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleBarColor(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        self.barColorState = SColor.fromString(key, defaultValue: self.barColorState)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_color", value: self.barColorState.key)
        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleBarBox(_ sender: NSControl) {
        self.barBoxState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_box", value: self.barBoxState)

        if self.barFrameState {
            self.barFrameSettingsView?.state = .off
            self.barFrameState = false
            Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_frame", value: self.barFrameState)
        }

        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleBarFrame(_ sender: NSControl) {
        self.barFrameState = controlState(sender)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_frame", value: self.barFrameState)

        if self.barBoxState {
            self.barBoxSettingsView?.state = .off
            self.barBoxState = false
            Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_box", value: self.barBoxState)
        }

        self.display()
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

final class QuotaIconWidget: WidgetWrapper {
    private var percentModeState: String = "remaining"
    private var colorState: SColor = .utilization
    private var percentage: Double?
    private var currentModule: MenuBarDisplayModuleRender?

    init(type: widget_t, title: String, preview: Bool = false) {
        super.init(type, title: title, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: 18 + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))

        self.canDrawConcurrently = true
        self.percentage = preview ? 0.72 : nil

        if !preview {
            self.percentModeState = Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_percentMode", defaultValue: self.percentModeState)
            self.colorState = SColor.fromString(Store.shared.string(key: "\(self.title)_\(self.type.rawValue)_color", defaultValue: self.colorState.key))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let value = percentage.map { max(0, min(1, $0)) }
        let color = CodexQuotaWidgetFormatter.color(
            colorState,
            value: value,
            reversed: percentModeState == "remaining"
        )

        switch type {
        case .ringIcon:
            drawRing(value: value, color: color)
        case .pieIcon:
            drawPie(value: value, color: color)
        default:
            break
        }

        setWidth(chartSize + (Constants.Widget.margin.x*2))
    }

    func setModule(_ module: MenuBarDisplayModuleRender) {
        currentModule = module
        let nextValue = CodexQuotaWidgetFormatter.percentage(module: module, mode: percentModeState)
        guard percentage != nextValue else { return }
        percentage = nextValue
        DispatchQueue.main.async {
            self.display()
        }
    }

    public override func settings() -> NSView {
        let view = SettingsContainerView()

        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Value"), component: selectView(
                action: #selector(self.togglePercentMode),
                items: QuotaPercentModes,
                selected: self.percentModeState
            )),
            PreferencesRow(localizedString("Color"), component: colorSelectView(
                action: #selector(self.toggleColor),
                items: SColor.allCases.filter({ $0 != .cluster && $0 != .pressure }),
                selected: self.colorState.key
            ))
        ]))

        return view
    }

    private func drawRing(value: Double?, color: NSColor) {
        let size = chartSize
        let lineWidth: CGFloat = 3
        let center = NSPoint(x: Constants.Widget.margin.x + size/2, y: frame.height/2)
        let radius = (size - lineWidth) / 2
        let background = NSBezierPath()
        background.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
        background.lineWidth = lineWidth
        background.lineCapStyle = .round
        NSColor.lightGray.withAlphaComponent(0.5).setStroke()
        background.stroke()

        guard let value else {
            return
        }

        let progress = NSBezierPath()
        progress.appendArc(
            withCenter: center,
            radius: radius,
            startAngle: 90,
            endAngle: 90 - (360 * CGFloat(value)),
            clockwise: true
        )
        progress.lineWidth = lineWidth
        progress.lineCapStyle = .round
        color.setStroke()
        progress.stroke()
    }

    private func drawPie(value: Double?, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else {
            return
        }

        let size = chartSize
        let arcWidth = size / 2
        let radius = (size - arcWidth) / 2
        let center = CGPoint(x: Constants.Widget.margin.x + size/2, y: frame.height/2)
        let activeValue = CGFloat(value ?? 0)
        let segments = [
            (value: activeValue, color: color),
            (value: max(0, 1 - activeValue), color: NSColor.lightGray.withAlphaComponent(0.5))
        ]

        context.saveGState()
        context.setShouldAntialias(true)
        context.setLineWidth(arcWidth)
        context.setLineCap(.butt)

        let fullCircle = 2 * CGFloat.pi
        var previousAngle = CGFloat.pi / 2
        for segment in segments.reversed() where segment.value > 0 {
            let currentAngle = previousAngle + (segment.value * fullCircle)
            context.setStrokeColor(segment.color.cgColor)
            context.addArc(
                center: center,
                radius: radius,
                startAngle: previousAngle,
                endAngle: currentAngle,
                clockwise: false
            )
            context.strokePath()
            previousAngle = currentAngle
        }
        context.restoreGState()
    }

    private var chartSize: CGFloat {
        frame.height + (2*Constants.Widget.margin.x)
    }

    @objc private func togglePercentMode(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        percentModeState = key
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_percentMode", value: key)
        if let currentModule {
            percentage = nil
            setModule(currentModule)
        } else {
            display()
        }
        notifyCodexStatsWidgetSettingsDidChange()
    }

    @objc private func toggleColor(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        colorState = SColor.fromString(key, defaultValue: colorState)
        Store.shared.set(key: "\(self.title)_\(self.type.rawValue)_color", value: colorState.key)
        display()
        notifyCodexStatsWidgetSettingsDidChange()
    }
}

// MARK: - Codex data adapter

struct CodexStatsWidgetData: Equatable {
    var text: String
    var fiveHourPercentText: String
    var weeklyPercentText: String
    var fiveHourPercent: Double
    var weeklyPercent: Double
    var fiveHourPercentage: Double?
    var weeklyPercentage: Double?
    var fiveHourResetMinutes: Int?
    var weeklyResetMinutes: Int?
    var moduleRenders: [MenuBarDisplayModuleID: MenuBarDisplayModuleRender]

    static let sample = CodexStatsWidgetData(
        text: "5H 10% · W 68%",
        fiveHourPercentText: "10%",
        weeklyPercentText: "68%",
        fiveHourPercent: 0.10,
        weeklyPercent: 0.68,
        fiveHourPercentage: 0.10,
        weeklyPercentage: 0.68,
        fiveHourResetMinutes: 84,
        weeklyResetMinutes: 8_940,
        moduleRenders: [
            .fiveHour: MenuBarDisplayModuleRender(
                id: .fiveHour,
                widgets: [.label, .twoLineText],
                mergeWidgets: false,
                text: "5H 10%",
                percentText: "10%",
                percent: 0.10,
                percentage: 0.10,
                resetMinutes: 84,
                resetDate: Date().addingTimeInterval(TimeInterval(84 * 60)),
                resetText: "1h 24m"
            ),
            .weekly: MenuBarDisplayModuleRender(
                id: .weekly,
                widgets: [.label, .twoLineText],
                mergeWidgets: false,
                text: "W 68%",
                percentText: "68%",
                percent: 0.68,
                percentage: 0.68,
                resetMinutes: 8_940,
                resetDate: Date().addingTimeInterval(TimeInterval(8_940 * 60)),
                resetText: "6d 5h"
            )
        ]
    )

    init(
        text: String,
        fiveHourPercentText: String,
        weeklyPercentText: String,
        fiveHourPercent: Double,
        weeklyPercent: Double,
        fiveHourPercentage: Double?,
        weeklyPercentage: Double?,
        fiveHourResetMinutes: Int?,
        weeklyResetMinutes: Int?,
        moduleRenders: [MenuBarDisplayModuleID: MenuBarDisplayModuleRender] = [:]
    ) {
        self.text = text
        self.fiveHourPercentText = fiveHourPercentText
        self.weeklyPercentText = weeklyPercentText
        self.fiveHourPercent = fiveHourPercent
        self.weeklyPercent = weeklyPercent
        self.fiveHourPercentage = fiveHourPercentage
        self.weeklyPercentage = weeklyPercentage
        self.fiveHourResetMinutes = fiveHourResetMinutes
        self.weeklyResetMinutes = weeklyResetMinutes
        self.moduleRenders = moduleRenders
    }

    init(snapshot: MenuBarDisplaySnapshot, text: String) {
        self.text = text.isEmpty ? "5H \(CodexQuotaDisplayText.missingValue) · W \(CodexQuotaDisplayText.missingValue)" : text
        self.fiveHourPercentText = Self.percentText(snapshot.quota.fiveHourMeter)
        self.weeklyPercentText = Self.percentText(snapshot.quota.weeklyMeter)
        self.fiveHourPercent = Self.percentValue(snapshot.quota.fiveHourMeter)
        self.weeklyPercent = Self.percentValue(snapshot.quota.weeklyMeter)
        self.fiveHourPercentage = Self.optionalPercentValue(snapshot.quota.fiveHourMeter)
        self.weeklyPercentage = Self.optionalPercentValue(snapshot.quota.weeklyMeter)
        self.fiveHourResetMinutes = Self.resetMinutes(snapshot.quota.fiveHourMeter)
        self.weeklyResetMinutes = Self.resetMinutes(snapshot.quota.weeklyMeter)
        self.moduleRenders = Self.moduleRenders(snapshot: snapshot)
    }

    init(render: MenuBarDisplayRender) {
        let fiveHour = render.modules.first { $0.id == .fiveHour } ?? Self.sample.module(.fiveHour)
        let weekly = render.modules.first { $0.id == .weekly } ?? Self.sample.module(.weekly)

        self.text = render.title.isEmpty ? "5H \(CodexQuotaDisplayText.missingValue) · W \(CodexQuotaDisplayText.missingValue)" : render.title
        self.fiveHourPercentText = fiveHour.percentText
        self.weeklyPercentText = weekly.percentText
        self.fiveHourPercent = fiveHour.percent
        self.weeklyPercent = weekly.percent
        self.fiveHourPercentage = fiveHour.percentage
        self.weeklyPercentage = weekly.percentage
        self.fiveHourResetMinutes = fiveHour.resetMinutes
        self.weeklyResetMinutes = weekly.resetMinutes
        self.moduleRenders = Dictionary(uniqueKeysWithValues: render.modules.map { ($0.id, $0) })
    }

    func module(_ id: MenuBarDisplayModuleID) -> MenuBarDisplayModuleRender {
        if let module = moduleRenders[id] {
            return module
        }
        if let sample = Self.sample.moduleRenders[id] {
            return sample
        }
        return MenuBarDisplayModuleRender(
            id: id,
            widgets: [.label, .twoLineText],
            mergeWidgets: false,
            text: "\(id.shortLabel) \(CodexQuotaDisplayText.missingValue)",
            percentText: CodexQuotaDisplayText.missingValue,
            percent: 0.5,
            percentage: nil,
            resetMinutes: nil,
            resetDate: nil,
            resetText: CodexQuotaDisplayText.missingValue
        )
    }

    private static func percentText(_ meter: CodexQuotaMeterSnapshot) -> String {
        meter.remainingPercent.map { "\($0)%" } ?? statusText(meter.statusText)
    }

    private static func percentValue(_ meter: CodexQuotaMeterSnapshot) -> Double {
        guard let percent = meter.remainingPercent else {
            return 0.5
        }
        return Double(max(0, min(100, percent))) / 100
    }

    private static func optionalPercentValue(_ meter: CodexQuotaMeterSnapshot) -> Double? {
        guard let percent = meter.remainingPercent else {
            return nil
        }
        return Double(max(0, min(100, percent))) / 100
    }

    private static func resetMinutes(_ meter: CodexQuotaMeterSnapshot) -> Int? {
        guard let resetDate = meter.resetDate else {
            return nil
        }
        return max(0, Int(resetDate.timeIntervalSinceNow / 60))
    }

    private static func moduleRenders(snapshot: MenuBarDisplaySnapshot) -> [MenuBarDisplayModuleID: MenuBarDisplayModuleRender] {
        let fiveHour = moduleRender(id: .fiveHour, meter: snapshot.quota.fiveHourMeter)
        let weekly = moduleRender(id: .weekly, meter: snapshot.quota.weeklyMeter)
        return [
            fiveHour.id: fiveHour,
            weekly.id: weekly
        ]
    }

    private static func moduleRender(
        id: MenuBarDisplayModuleID,
        meter: CodexQuotaMeterSnapshot
    ) -> MenuBarDisplayModuleRender {
        let percentText = percentText(meter)
        let percent = percentValue(meter)
        let percentage = optionalPercentValue(meter)
        let resetMinutes = resetMinutes(meter)
        let resetText = resetMinutes.map { Double($0 * 60).printSecondsToHoursMinutesSeconds(short: true) } ?? CodexQuotaDisplayText.missingValue

        return MenuBarDisplayModuleRender(
            id: id,
            widgets: [.label, .twoLineText],
            mergeWidgets: false,
            text: "\(id.shortLabel) \(percentText)",
            percentText: percentText,
            percent: percent,
            percentage: percentage,
            resetMinutes: resetMinutes,
            resetDate: meter.resetDate,
            resetText: resetText
        )
    }

    private static func statusText(_ text: String) -> String {
        switch text {
        case "Sign in to load":
            return "Sign in"
        case "Not loaded":
            return CodexQuotaDisplayText.missingValue
        case "Unavailable", "Not available", "Not supported":
            return CodexQuotaDisplayText.missingValue
        default:
            return text
        }
    }
}

private enum CodexStatsWidgetConfig {
    static let moduleName = "Codex"
    static let widgetStoreKey = "\(moduleName)_widget"

    static func configuration(
        for type: MenuBarDisplayWidgetType,
        moduleID: MenuBarDisplayModuleID? = nil
    ) -> NSDictionary {
        switch type {
        case .label:
            return [
                "Default": true,
                "Title": moduleID?.verticalLabel ?? "5H"
            ]
        case .percentText:
            return [
                "Default": false,
                "Preview": ["Value": "72%"]
            ]
        case .countdownText:
            return [
                "Default": false,
                "Preview": ["Value": "1:24"]
            ]
        case .twoLineText:
            return [
                "Default": true,
                "Preview": ["Value": "72%, 1:24"]
            ]
        case .batteryIcon, .verticalBatteryIcon, .ringIcon, .pieIcon:
            return [
                "Default": false,
                "Preview": ["Value": "0.72"]
            ]
        case .text:
            return ["Default": false]
        case .mini:
            var configuration: [String: Any] = [
                "Default": false,
                "Label": true,
                "Color": "monochrome",
                "Preview": ["Value": "0.10"]
            ]
            if let moduleID {
                configuration["Title"] = moduleID.shortLabel
            }
            return configuration as NSDictionary
        case .memory:
            return [
                "Default": true,
                "Preview": ["Value": "10%, 68%"]
            ]
        case .batteryDetails:
            return ["Default": false]
        }
    }
}

final class CodexStatsMiniPairWidget: WidgetWrapper {
    private let fiveHour: Mini
    private let weekly: Mini

    init(config: NSDictionary?, preview: Bool = false) {
        fiveHour = Mini(title: "5H", config: config, preview: preview)
        weekly = Mini(title: "W", config: config, preview: preview)
        super.init(.mini, title: CodexStatsWidgetConfig.moduleName, frame: CGRect(
            x: 0,
            y: Constants.Widget.margin.y,
            width: 31 * 2 + Constants.Widget.spacing,
            height: Constants.Widget.height - (2 * Constants.Widget.margin.y)
        ))
        fiveHour.widthHandler = { [weak self] in self?.layoutWidgets() }
        weekly.widthHandler = { [weak self] in self?.layoutWidgets() }
        addSubview(fiveHour)
        addSubview(weekly)
        layoutWidgets()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setData(_ data: CodexStatsWidgetData) {
        fiveHour.setValue(data.fiveHourPercent)
        weekly.setValue(data.weeklyPercent)
        layoutWidgets()
    }

    private func layoutWidgets() {
        fiveHour.setFrameOrigin(NSPoint(x: 0, y: 0))
        weekly.setFrameOrigin(NSPoint(x: fiveHour.frame.width + Constants.Widget.spacing, y: 0))
        setContainerWidth(fiveHour.frame.width + weekly.frame.width + Constants.Widget.spacing)
    }

    private func setContainerWidth(_ width: CGFloat) {
        shadowSize.width = width
        setFrameSize(NSSize(width: width, height: frame.height))
        widthHandler?()
    }
}

final class CodexStatsBatteryDetailsPairWidget: WidgetWrapper {
    private let fiveHour: BatteryDetailsWidget
    private let weekly: BatteryDetailsWidget

    init(config: NSDictionary?, preview: Bool = false) {
        Store.shared.set(key: "5H_battery_details_mode", value: "percentageAndTime")
        Store.shared.set(key: "W_battery_details_mode", value: "percentageAndTime")
        fiveHour = BatteryDetailsWidget(title: "5H", preview: preview)
        weekly = BatteryDetailsWidget(title: "W", preview: preview)
        super.init(.batteryDetails, title: CodexStatsWidgetConfig.moduleName, frame: CGRect(
            x: Constants.Widget.margin.x,
            y: Constants.Widget.margin.y,
            width: 40 + Constants.Widget.spacing,
            height: Constants.Widget.height - (2 * Constants.Widget.margin.y)
        ))
        fiveHour.widthHandler = { [weak self] in self?.layoutWidgets() }
        weekly.widthHandler = { [weak self] in self?.layoutWidgets() }
        addSubview(fiveHour)
        addSubview(weekly)
        if preview {
            applyMeasuredWidth(fiveHour, percentage: 0.72, time: 415)
            applyMeasuredWidth(weekly, percentage: 0.72, time: 415)
        }
        layoutWidgets()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setData(_ data: CodexStatsWidgetData) {
        fiveHour.setValue(percentage: data.fiveHourPercentage, time: data.fiveHourResetMinutes ?? 0)
        weekly.setValue(percentage: data.weeklyPercentage, time: data.weeklyResetMinutes ?? 0)
        applyMeasuredWidth(fiveHour, percentage: data.fiveHourPercentage, time: data.fiveHourResetMinutes ?? 0)
        applyMeasuredWidth(weekly, percentage: data.weeklyPercentage, time: data.weeklyResetMinutes ?? 0)
        layoutWidgets()
    }

    private func layoutWidgets() {
        fiveHour.setFrameOrigin(NSPoint(x: 0, y: 0))
        weekly.setFrameOrigin(NSPoint(x: fiveHour.frame.width + Constants.Widget.spacing, y: 0))
        setContainerWidth(fiveHour.frame.width + weekly.frame.width + Constants.Widget.spacing)
    }

    private func setContainerWidth(_ width: CGFloat) {
        shadowSize.width = width
        setFrameSize(NSSize(width: width, height: frame.height))
        widthHandler?()
    }

    private func applyMeasuredWidth(_ widget: BatteryDetailsWidget, percentage: Double?, time: Int) {
        let width = Self.measuredWidth(percentage: percentage, time: time)
        widget.shadowSize.width = width
        widget.setFrameSize(NSSize(width: width, height: widget.frame.height))
    }

    private static func measuredWidth(percentage: Double?, time: Int) -> CGFloat {
        var value = CodexQuotaDisplayText.missingValue
        if let percentage {
            value = "\(Int((percentage.rounded(toPlaces: 2)) * 100))%"
        }

        guard time > 0 else {
            return max(20, value.widthOfString(usingFont: .systemFont(ofSize: 12, weight: .regular))).rounded(.up)
        }

        let timeValue = Double(time*60).printSecondsToHoursMinutesSeconds(short: true)
        let font = NSFont.systemFont(ofSize: 9, weight: .regular)
        return max(20, max(
            value.widthOfString(usingFont: font),
            timeValue.widthOfString(usingFont: font)
        )).rounded(.up)
    }
}

private struct CodexStatsMenuBarWidgetKey: Hashable {
    let moduleID: MenuBarDisplayModuleID
    let type: MenuBarDisplayWidgetType

    var rawValue: String {
        "\(moduleID.rawValue)_\(type.rawValue)"
    }

    var identifier: NSUserInterfaceItemIdentifier {
        NSUserInterfaceItemIdentifier(rawValue)
    }
}

private enum CodexStatsMenuBarSpacing {
    static var widget: CGFloat { Constants.Widget.spacing }
    static var module: CGFloat { Constants.Widget.spacing * 2 }

    static func after(
        _ key: CodexStatsMenuBarWidgetKey,
        before nextKey: CodexStatsMenuBarWidgetKey?,
        moduleRenders: [MenuBarDisplayModuleID: MenuBarDisplayModuleRender]
    ) -> CGFloat {
        guard let nextKey else {
            return widget
        }
        guard key.moduleID == nextKey.moduleID else {
            return module
        }
        return moduleRenders[key.moduleID]?.mergeWidgets == true ? widget : module
    }
}

final class CodexStatsMenuBarView: NSView {
    var clickHandler: ((NSEvent?) -> Void)?

    func addWidget(_ view: NSView) {
        addSubview(view)
    }

    func removeWidget(identifier: NSUserInterfaceItemIdentifier) {
        if let view = subviews.first(where: { $0.identifier == identifier }) {
            view.removeFromSuperview()
        }
    }

    fileprivate func recalculate(
        _ keys: [CodexStatsMenuBarWidgetKey],
        moduleRenders: [MenuBarDisplayModuleID: MenuBarDisplayModuleRender]
    ) {
        var x = Constants.Widget.spacing
        keys.enumerated().forEach { index, key in
            if let view = subviews.first(where: { $0.identifier == key.identifier }) {
                view.setFrameOrigin(NSPoint(x: x, y: view.frame.origin.y))
                let nextKey = keys.indices.contains(index + 1) ? keys[index + 1] : nil
                x = view.frame.origin.x + view.frame.width + CodexStatsMenuBarSpacing.after(
                    key,
                    before: nextKey,
                    moduleRenders: moduleRenders
                )
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        if let clickHandler {
            clickHandler(event)
            return
        }
        super.mouseDown(with: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        if let clickHandler {
            clickHandler(event)
            return
        }
        super.rightMouseDown(with: event)
    }
}

@MainActor
final class CodexStatsMenuBar {
    private let statusItem: NSStatusItem
    private let view = CodexStatsMenuBarView()
    private var widgets: [CodexStatsMenuBarWidgetKey: WidgetWrapper] = [:]
    private var activeKeys: [CodexStatsMenuBarWidgetKey] = []
    private var activeModuleRenders: [MenuBarDisplayModuleID: MenuBarDisplayModuleRender] = [:]
    private var needsWidgetRebuild = false
    var clickHandler: ((NSEvent?) -> Void)? {
        didSet {
            view.clickHandler = clickHandler
            widgets.values.forEach { widget in
                widget.onClick = { [weak self] in
                    self?.clickHandler?(NSApp.currentEvent)
                }
            }
        }
    }

    init(statusItem: NSStatusItem) {
        self.statusItem = statusItem
        if let button = statusItem.button {
            updateWidgetHeight(from: button)
            button.addSubview(view)
            button.image = NSImage()
            button.imagePosition = .imageOnly
            button.title = ""
        }
    }

    func setWidgets(_ types: [MenuBarDisplayWidgetType]) {
        let module = MenuBarDisplayModuleRender(
            id: .fiveHour,
            widgets: types,
            mergeWidgets: false,
            text: "5H --",
            percentText: CodexQuotaDisplayText.missingValue,
            percent: 0.5,
            percentage: nil,
            resetMinutes: nil,
            resetDate: nil,
            resetText: CodexQuotaDisplayText.missingValue
        )
        setModules(types.isEmpty ? [] : [module])
    }

    func invalidateWidgets() {
        needsWidgetRebuild = true
    }

    func setModules(_ modules: [MenuBarDisplayModuleRender]) {
        if let button = statusItem.button {
            updateWidgetHeight(from: button)
        }

        if needsWidgetRebuild {
            activeKeys.forEach { key in
                view.removeWidget(identifier: key.identifier)
            }
            widgets.removeAll()
            activeKeys.removeAll()
            needsWidgetRebuild = false
        }

        let nextModuleRenders = Dictionary(uniqueKeysWithValues: modules.map { ($0.id, $0) })
        let nextKeys = modules.flatMap { module in
            module.widgets.map {
                CodexStatsMenuBarWidgetKey(moduleID: module.id, type: $0)
            }
        }
        let modulesChanged = nextModuleRenders != activeModuleRenders
        activeModuleRenders = nextModuleRenders
        guard nextKeys != activeKeys || modulesChanged else {
            return
        }
        guard nextKeys != activeKeys else {
            recalculateWidth()
            return
        }

        Store.shared.set(
            key: CodexStatsWidgetConfig.widgetStoreKey,
            value: nextKeys.map(\.rawValue).joined(separator: ",")
        )

        Set(activeKeys).subtracting(nextKeys).forEach { key in
            view.removeWidget(identifier: key.identifier)
            widgets[key] = nil
        }

        nextKeys.forEach { key in
            if widgets[key] == nil {
                let widget = makeWidget(key.type, moduleID: key.moduleID)
                widget.identifier = key.identifier
                widget.widthHandler = { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.recalculateWidth()
                    }
                }
                widget.onClick = { [weak self] in
                    self?.clickHandler?(NSApp.currentEvent)
                }
                widgets[key] = widget
                view.addWidget(widget)
            }
        }

        activeKeys = nextKeys
        recalculateWidth()
    }

    func update(data: CodexStatsWidgetData) {
        activeKeys.forEach { key in
            guard let widget = widgets[key] else {
                return
            }
            CodexStatsWidgetPreviewFactory.update(widget, data: data, moduleID: key.moduleID)
        }
        recalculateWidth()
    }

    private func makeWidget(_ type: MenuBarDisplayWidgetType, moduleID: MenuBarDisplayModuleID) -> WidgetWrapper {
        let config = CodexStatsWidgetConfig.configuration(for: type, moduleID: moduleID)
        let title = moduleID.statsTitle
        switch type {
        case .label:
            return Label(title: title, config: config)
        case .percentText:
            return QuotaSingleLineTextWidget(type: .percentText, title: title, item: "percent")
        case .countdownText:
            return QuotaSingleLineTextWidget(type: .countdownText, title: title, item: "countdown")
        case .twoLineText:
            return QuotaTwoLineTextWidget(title: title)
        case .batteryIcon:
            return QuotaBatteryIconWidget(title: title)
        case .verticalBatteryIcon:
            return QuotaBatteryIconWidget(type: .verticalBatteryIcon, title: title)
        case .ringIcon:
            return QuotaIconWidget(type: .ringIcon, title: title)
        case .pieIcon:
            return QuotaIconWidget(type: .pieIcon, title: title)
        case .text:
            return TextWidget(title: title, config: config)
        case .mini:
            return Mini(title: title, config: config)
        case .memory:
            return MemoryWidget(title: title, config: config)
        case .batteryDetails:
            let modeKey = "\(title)_battery_details_mode"
            if !Store.shared.exist(key: modeKey) {
                Store.shared.set(key: modeKey, value: "percentageAndTime")
            }
            return BatteryDetailsWidget(title: title)
        }
    }

    private func recalculateWidth() {
        let buttonHeight = statusItem.button?.bounds.height ?? Constants.Widget.height
        let activeWidgets = activeKeys.compactMap { widgets[$0] }
        let width = activeWidgets.map(\.frame.width).reduce(0, +)
            + spacingWidth(for: activeKeys)
            + Constants.Widget.spacing * 2
        let itemWidth = max(18, ceil(width))

        statusItem.length = itemWidth
        let viewHeight = Constants.Widget.height
        let y = max(0, floor((buttonHeight - viewHeight) / 2))
        view.setFrameOrigin(NSPoint(x: 0, y: y))
        view.setFrameSize(NSSize(width: itemWidth, height: viewHeight))
        view.recalculate(activeKeys, moduleRenders: activeModuleRenders)
    }

    private func spacingWidth(for keys: [CodexStatsMenuBarWidgetKey]) -> CGFloat {
        guard keys.count > 1 else {
            return 0
        }

        return keys.dropLast().enumerated().reduce(CGFloat(0)) { partial, item in
            let index = item.offset
            let key = item.element
            let nextKey = keys[index + 1]
            return partial + CodexStatsMenuBarSpacing.after(
                key,
                before: nextKey,
                moduleRenders: activeModuleRenders
            )
        }
    }

    private func updateWidgetHeight(from button: NSStatusBarButton) {
        let buttonHeight = button.bounds.height
        guard buttonHeight > 0 else {
            return
        }
        Constants.Widget.heightOverride = buttonHeight
    }
}

enum CodexStatsWidgetPreviewFactory {
    static func makeWidget(_ type: MenuBarDisplayWidgetType, data: CodexStatsWidgetData = .sample) -> WidgetWrapper {
        let config = CodexStatsWidgetConfig.configuration(for: type)
        let widget: WidgetWrapper
        switch type {
        case .label:
            widget = Label(title: CodexStatsWidgetConfig.moduleName, config: config)
        case .percentText:
            widget = QuotaSingleLineTextWidget(type: .percentText, title: CodexStatsWidgetConfig.moduleName, item: "percent", preview: true)
        case .countdownText:
            widget = QuotaSingleLineTextWidget(type: .countdownText, title: CodexStatsWidgetConfig.moduleName, item: "countdown", preview: true)
        case .twoLineText:
            widget = QuotaTwoLineTextWidget(title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .batteryIcon:
            widget = QuotaBatteryIconWidget(title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .verticalBatteryIcon:
            widget = QuotaBatteryIconWidget(type: .verticalBatteryIcon, title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .ringIcon:
            widget = QuotaIconWidget(type: .ringIcon, title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .pieIcon:
            widget = QuotaIconWidget(type: .pieIcon, title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .text:
            widget = TextWidget(title: CodexStatsWidgetConfig.moduleName, config: config, preview: true)
        case .mini:
            widget = CodexStatsMiniPairWidget(config: config, preview: true)
        case .memory:
            widget = MemoryWidget(title: CodexStatsWidgetConfig.moduleName, config: config, preview: true)
        case .batteryDetails:
            widget = CodexStatsBatteryDetailsPairWidget(config: config, preview: true)
        }
        update(widget, data: data)
        widget.display()
        return widget
    }

    static func makeWidget(
        _ type: MenuBarDisplayWidgetType,
        moduleID: MenuBarDisplayModuleID,
        preview: Bool = false
    ) -> WidgetWrapper {
        let config = CodexStatsWidgetConfig.configuration(for: type, moduleID: moduleID)
        let title = moduleID.statsTitle
        let widget: WidgetWrapper

        switch type {
        case .label:
            widget = Label(title: title, config: config)
        case .percentText:
            widget = QuotaSingleLineTextWidget(type: .percentText, title: title, item: "percent", preview: preview)
        case .countdownText:
            widget = QuotaSingleLineTextWidget(type: .countdownText, title: title, item: "countdown", preview: preview)
        case .twoLineText:
            widget = QuotaTwoLineTextWidget(title: title, preview: preview)
        case .batteryIcon:
            widget = QuotaBatteryIconWidget(title: title, preview: preview)
        case .verticalBatteryIcon:
            widget = QuotaBatteryIconWidget(type: .verticalBatteryIcon, title: title, preview: preview)
        case .ringIcon:
            widget = QuotaIconWidget(type: .ringIcon, title: title, preview: preview)
        case .pieIcon:
            widget = QuotaIconWidget(type: .pieIcon, title: title, preview: preview)
        case .text:
            widget = TextWidget(title: title, config: config, preview: preview)
        case .mini:
            widget = Mini(title: title, config: config, preview: preview)
        case .memory:
            widget = MemoryWidget(title: title, config: config, preview: preview)
        case .batteryDetails:
            let modeKey = "\(title)_battery_details_mode"
            if !preview && !Store.shared.exist(key: modeKey) {
                Store.shared.set(key: modeKey, value: "percentageAndTime")
            }
            widget = BatteryDetailsWidget(title: title, preview: preview)
        }

        return widget
    }

    static func update(_ widget: NSView, data: CodexStatsWidgetData) {
        switch widget {
        case let widget as TextWidget:
            widget.setValue(data.text)
        case let widget as QuotaSingleLineTextWidget:
            widget.setModule(data.module(.fiveHour))
        case let widget as QuotaTwoLineTextWidget:
            widget.setModule(data.module(.fiveHour))
        case let widget as QuotaBatteryIconWidget:
            widget.setModule(data.module(.fiveHour))
        case let widget as QuotaIconWidget:
            widget.setModule(data.module(.fiveHour))
        case let widget as CodexStatsMiniPairWidget:
            widget.setData(data)
        case let widget as MemoryWidget:
            widget.setValue((data.fiveHourPercentText, data.weeklyPercentText), usedPercentage: data.fiveHourPercent)
        case let widget as CodexStatsBatteryDetailsPairWidget:
            widget.setData(data)
        default:
            break
        }
    }

    static func update(
        _ widget: NSView,
        data: CodexStatsWidgetData,
        moduleID: MenuBarDisplayModuleID
    ) {
        let module = data.module(moduleID)

        switch widget {
        case let widget as TextWidget:
            widget.setValue(module.text)
        case let widget as QuotaSingleLineTextWidget:
            widget.setModule(module)
        case let widget as QuotaTwoLineTextWidget:
            widget.setModule(module)
        case let widget as QuotaBatteryIconWidget:
            widget.setModule(module)
        case let widget as QuotaIconWidget:
            widget.setModule(module)
        case let widget as Mini:
            widget.setValue(module.percent)
        case let widget as MemoryWidget:
            widget.setValue((module.percentText, module.resetText), usedPercentage: module.percent)
        case let widget as BatteryDetailsWidget:
            widget.setValue(percentage: module.percentage, time: module.resetMinutes ?? 0)
        default:
            break
        }
    }

    static func selectorImage(for type: MenuBarDisplayWidgetType, data: CodexStatsWidgetData = .sample) -> NSImage {
        let config = CodexStatsWidgetConfig.configuration(for: type)
        let widget: WidgetWrapper
        switch type {
        case .label:
            widget = Label(title: CodexStatsWidgetConfig.moduleName, config: config)
        case .percentText:
            widget = QuotaSingleLineTextWidget(type: .percentText, title: CodexStatsWidgetConfig.moduleName, item: "percent", preview: true)
        case .countdownText:
            widget = QuotaSingleLineTextWidget(type: .countdownText, title: CodexStatsWidgetConfig.moduleName, item: "countdown", preview: true)
        case .twoLineText:
            widget = QuotaTwoLineTextWidget(title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .batteryIcon:
            widget = QuotaBatteryIconWidget(title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .verticalBatteryIcon:
            widget = QuotaBatteryIconWidget(type: .verticalBatteryIcon, title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .ringIcon:
            widget = QuotaIconWidget(type: .ringIcon, title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .pieIcon:
            widget = QuotaIconWidget(type: .pieIcon, title: CodexStatsWidgetConfig.moduleName, preview: true)
        case .text:
            widget = TextWidget(title: CodexStatsWidgetConfig.moduleName, config: config, preview: true)
        case .mini:
            widget = CodexStatsMiniPairWidget(config: config, preview: true)
        case .memory:
            widget = MemoryWidget(title: CodexStatsWidgetConfig.moduleName, config: config, preview: true)
        case .batteryDetails:
            widget = CodexStatsBatteryDetailsPairWidget(config: config, preview: true)
        }
        update(widget, data: data)
        return selectorImage(from: widget)
    }

    static func selectorImage(for type: MenuBarDisplayWidgetType, moduleID: MenuBarDisplayModuleID) -> NSImage {
        let widget = makeWidget(type, moduleID: moduleID, preview: true)
        update(widget, data: .sample, moduleID: moduleID)
        return selectorImage(from: widget)
    }

    private static func selectorImage(from widget: WidgetWrapper) -> NSImage {
        widget.display()
        widget.layoutSubtreeIfNeeded()
        _ = widget.dataWithPDF(inside: widget.bounds)

        var width = max(widget.bounds.width, widget.shadowSize.width)
        switch widget {
        case is MemoryWidget:
            width += 8 + Constants.Widget.spacing*2
        case let widget as QuotaBatteryIconWidget where widget.type == .batteryIcon:
            width -= 3
        default:
            break
        }

        let r = NSRect(
            x: -widget.frame.origin.x/2,
            y: 0,
            width: width - widget.frame.origin.x,
            height: widget.bounds.height
        )
        return NSImage(data: widget.dataWithPDF(inside: r)) ?? NSImage(size: widget.bounds.size)
    }

}

private final class CodexStatsSelectorWidget {
    let moduleID: MenuBarDisplayModuleID
    let component: MenuBarDisplayComponentDefinition
    let image: NSImage
    let isActive: Bool
    let defaultPosition: Int

    var id: String {
        "\(moduleID.rawValue)_\(component.type.rawValue)"
    }

    init(
        moduleID: MenuBarDisplayModuleID,
        component: MenuBarDisplayComponentDefinition,
        isActive: Bool,
        defaultPosition: Int
    ) {
        self.moduleID = moduleID
        self.component = component
        self.isActive = isActive
        self.defaultPosition = defaultPosition
        self.image = CodexStatsWidgetPreviewFactory.selectorImage(for: component.type, moduleID: moduleID)
    }
}

private final class CodexStatsWidgetSelectorView: NSStackView {
    private var moved: Bool = false
    private let onMove: (MenuBarDisplayComponentDefinition, MenuBarDisplayComponentDefinition?) -> Void

    private var background: NSVisualEffectView = {
        let view = NSVisualEffectView(frame: .zero)
        view.blendingMode = .withinWindow
        view.translatesAutoresizingMaskIntoConstraints = false
        if #available(macOS 26.0, *) {
            view.material = .titlebar
        } else {
            view.material = .contentBackground
        }
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = 5
        return view
    }()

    private var separator: NSView?

    init(
        widgets: [CodexStatsSelectorWidget],
        onToggle: @escaping (MenuBarDisplayComponentDefinition) -> Void,
        onMove: @escaping (MenuBarDisplayComponentDefinition, MenuBarDisplayComponentDefinition?) -> Void
    ) {
        self.onMove = onMove

        super.init(frame: NSRect.zero)

        self.translatesAutoresizingMaskIntoConstraints = false
        self.wantsLayer = true
        self.edgeInsets = NSEdgeInsets(
            top: Constants.Settings.margin,
            left: Constants.Settings.margin,
            bottom: Constants.Settings.margin,
            right: Constants.Settings.margin
        )
        self.spacing = Constants.Settings.margin

        var active: [CodexStatsWidgetSelectorPreview] = []
        var inactive: [CodexStatsWidgetSelectorPreview] = []

        widgets.forEach { widget in
            let preview = CodexStatsWidgetSelectorPreview(widget: widget) { state in
                if state != widget.isActive {
                    onToggle(widget.component)
                }
            }

            if widget.isActive {
                active.append(preview)
            } else {
                inactive.append(preview)
            }
        }

        active.sort { $0.position < $1.position }
        inactive.sort { $0.position < $1.position }

        active.forEach { widget in
            self.addArrangedSubview(widget)
        }

        let separator = NSView()
        separator.identifier = NSUserInterfaceItemIdentifier(rawValue: "separator")
        separator.wantsLayer = true
        separator.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(isDarkMode ? 0.35 : 0.15).cgColor
        self.addArrangedSubview(separator)
        self.separator = separator

        inactive.forEach { widget in
            self.addArrangedSubview(widget)
        }

        self.addArrangedSubview(NSView())
        self.addSubview(self.background, positioned: .below, relativeTo: .none)

        NSLayoutConstraint.activate([
            self.heightAnchor.constraint(equalToConstant: Constants.Widget.height + (Constants.Settings.margin*2)),
            separator.widthAnchor.constraint(equalToConstant: 1),
            separator.heightAnchor.constraint(equalTo: self.heightAnchor, constant: -18),
            self.background.widthAnchor.constraint(equalTo: self.widthAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateLayer() {
        self.background.setFrameSize(self.frame.size)
        self.separator?.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(isDarkMode ? 0.35 : 0.15).cgColor
    }

    override func mouseUp(with event: NSEvent) {
        guard !self.moved else { return }
        let location = convert(event.locationInWindow, from: nil)
        guard let target = preview(at: location),
              let targetIndex = index(of: target),
              let separatorIndex = separatorIndex()
        else {
            super.mouseUp(with: event)
            return
        }

        toggle(target, from: targetIndex, separatorIndex: separatorIndex)
    }

    override func mouseDown(with event: NSEvent) {
        self.moved = false
        let location = convert(event.locationInWindow, from: nil)
        guard let target = preview(at: location),
              let window = self.window
        else {
            super.mouseDown(with: event)
            return
        }

        let copy = CodexStatsViewCopy(target)
        copy.zPosition = 2
        copy.transform = CATransform3DMakeScale(0.9, 0.9, 1)

        target.subviews.forEach { $0.isHidden = true }
        self.layer?.addSublayer(copy)

        defer {
            copy.removeFromSuperlayer()
            target.subviews.forEach { $0.isHidden = false }
        }

        var newIndex = -1
        let originCenter = target.frame.midX
        let originX = target.frame.origin.x
        let startX = convert(event.locationInWindow, from: nil).x

        window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: 1e6, mode: .eventTracking) { event, stop in
            guard let event else {
                stop.pointee = true
                return
            }

            if event.type == .leftMouseDragged {
                let currentX = self.convert(event.locationInWindow, from: nil).x
                let diff = currentX - startX

                CATransaction.begin()
                CATransaction.setDisableActions(true)
                copy.frame.origin.x = originX + diff
                CATransaction.commit()

                let reordered = self.arrangedSubviews.map {
                    (view: $0, x: $0 !== target ? $0.frame.midX : originCenter + diff)
                }.sorted { $0.x < $1.x }.map(\.view)

                guard let nextIndex = reordered.firstIndex(where: { $0 === target }),
                      let previousIndex = self.index(of: target)
                else {
                    stop.pointee = true
                    return
                }

                if nextIndex != previousIndex && nextIndex < self.arrangedSubviews.count - 1 {
                    newIndex = nextIndex
                    self.move(target, to: nextIndex)
                    self.layoutSubtreeIfNeeded()
                    self.syncPositions()
                }

                self.moved = abs(diff) > 1
            } else {
                if self.moved || newIndex != -1 {
                    self.finishDragging(target)
                } else if let targetIndex = self.index(of: target),
                          let separatorIndex = self.separatorIndex() {
                    self.toggle(target, from: targetIndex, separatorIndex: separatorIndex)
                }
                self.moved = true
                stop.pointee = true
            }
        }
    }

    private func finishDragging(_ target: CodexStatsWidgetSelectorPreview) {
        guard let targetIndex = index(of: target),
              let separatorIndex = separatorIndex()
        else {
            return
        }

        let isActive = targetIndex < separatorIndex
        if isActive != target.isActive {
            target.status(isActive)
        }

        if isActive {
            onMove(target.component, nextActiveComponent(after: target))
        }
    }

    private func preview(at point: NSPoint) -> CodexStatsWidgetSelectorPreview? {
        arrangedSubviews.first { view in
            view.hitTest(point) != nil
        } as? CodexStatsWidgetSelectorPreview
    }

    private func index(of view: NSView) -> Int? {
        arrangedSubviews.firstIndex { $0 === view }
    }

    private func separatorIndex() -> Int? {
        arrangedSubviews.firstIndex { $0.identifier?.rawValue == "separator" }
    }

    private func move(_ view: NSView, to index: Int) {
        removeArrangedSubview(view)
        view.removeFromSuperviewWithoutNeedingDisplay()
        insertArrangedSubview(view, at: index)
    }

    private func toggle(
        _ target: CodexStatsWidgetSelectorPreview,
        from targetIndex: Int,
        separatorIndex: Int
    ) {
        move(target, to: separatorIndex)
        syncPositions()
        target.status(separatorIndex < targetIndex)
    }

    private func syncPositions() {
        arrangedSubviews.compactMap { $0 as? CodexStatsWidgetSelectorPreview }.enumerated().forEach { index, preview in
            preview.position = index
        }
    }

    private func nextActiveComponent(after target: CodexStatsWidgetSelectorPreview) -> MenuBarDisplayComponentDefinition? {
        guard let targetIndex = index(of: target),
              let separatorIndex = separatorIndex()
        else {
            return nil
        }

        return arrangedSubviews[(targetIndex + 1)..<separatorIndex]
            .compactMap { $0 as? CodexStatsWidgetSelectorPreview }
            .first?
            .component
    }
}

final class CodexStatsWidgetSelectorHostView: NSView {
    private let scrollView = NSScrollView()
    private var selectorView: CodexStatsWidgetSelectorView?
    private var scrollConstraints: [NSLayoutConstraint] = []
    private var heightConstraint: NSLayoutConstraint?

    func configure(
        moduleID: MenuBarDisplayModuleID,
        activeComponents: [MenuBarDisplayComponentDefinition],
        inactiveComponents: [MenuBarDisplayComponentDefinition],
        onToggle: @escaping (MenuBarDisplayComponentDefinition) -> Void,
        onMove: @escaping (MenuBarDisplayComponentDefinition, MenuBarDisplayComponentDefinition?) -> Void
    ) {
        ensureScrollView()

        let widgets = activeComponents.enumerated().map { index, component in
            CodexStatsSelectorWidget(
                moduleID: moduleID,
                component: component,
                isActive: true,
                defaultPosition: index
            )
        } + inactiveComponents.enumerated().map { index, component in
            CodexStatsSelectorWidget(
                moduleID: moduleID,
                component: component,
                isActive: false,
                defaultPosition: activeComponents.count + index
            )
        }

        let selector = CodexStatsWidgetSelectorView(
            widgets: widgets,
            onToggle: onToggle,
            onMove: onMove
        )
        let height = Constants.Widget.height + (Constants.Settings.margin*2)
        selector.layoutSubtreeIfNeeded()
        selector.setFrameSize(NSSize(
            width: max(selector.fittingSize.width, bounds.width),
            height: height
        ))
        scrollView.documentView = selector

        if heightConstraint == nil {
            let heightConstraint = heightAnchor.constraint(equalToConstant: height)
            heightConstraint.isActive = true
            self.heightConstraint = heightConstraint
        }
        selectorView = selector
    }

    override func layout() {
        super.layout()
        guard let selectorView else {
            return
        }
        let height = Constants.Widget.height + (Constants.Settings.margin*2)
        selectorView.setFrameSize(NSSize(
            width: max(selectorView.fittingSize.width, bounds.width),
            height: height
        ))
    }

    private func ensureScrollView() {
        guard scrollView.superview == nil else {
            return
        }
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        addSubview(scrollView)

        scrollConstraints = [
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]
        NSLayoutConstraint.activate(scrollConstraints)
    }
}

final class CodexStatsWidgetSettingsHostView: NSStackView {
    private var retainedWidgets: [WidgetWrapper] = []
    private var configurationKey: String = ""
    private var mergeWidgetsCallback: ((Bool) -> Void)?
    private weak var mergeWidgetsSwitch: NSControl?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        orientation = .vertical
        alignment = .width
        distribution = .fill
        spacing = 0
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        let size = super.intrinsicContentSize
        return NSSize(width: NSView.noIntrinsicMetric, height: size.height)
    }

    func configure(
        moduleID: MenuBarDisplayModuleID,
        widgets: [MenuBarDisplayWidgetType],
        mergeWidgets: Bool,
        onMergeWidgetsChange: @escaping (Bool) -> Void
    ) {
        let nextKey = "\(moduleID.rawValue):\(widgets.map(\.rawValue).joined(separator: ","))"
        mergeWidgetsCallback = onMergeWidgetsChange
        guard nextKey != configurationKey else {
            toggleNSControlState(mergeWidgetsSwitch, state: mergeWidgets ? .on : .off)
            return
        }

        configurationKey = nextKey
        arrangedSubviews.forEach { view in
            removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        retainedWidgets.removeAll()

        let configurableWidgets = widgets.filter {
            $0 != .label && MenuBarDisplayComponentCatalog.types.contains($0)
        }
        guard !configurableWidgets.isEmpty else {
            addArrangedSubview(CodexStatsEmptySettingsView("No available widgets to configure"))
            invalidateIntrinsicContentSize()
            return
        }

        if widgets.count > 1 {
            let button = switchView(
                action: #selector(toggleMergeWidgets),
                state: mergeWidgets
            )
            if let control = button as? NSControl {
                control.target = self
                mergeWidgetsSwitch = control
            }
            addArrangedSubview(PreferencesSection([
                PreferencesRow(localizedString("Merge widgets"), component: button)
            ]))
        }

        configurableWidgets.enumerated().forEach { index, type in
            let widget = CodexStatsWidgetPreviewFactory.makeWidget(type, moduleID: moduleID)
            let settingsView = widget.settings()
            bindActionTargets(in: settingsView, to: widget)
            retainedWidgets.append(widget)
            let image = MenuBarDisplayComponentCatalog.definition(for: type).map {
                CodexStatsSelectorWidget(
                    moduleID: moduleID,
                    component: $0,
                    isActive: true,
                    defaultPosition: index
                ).image
            } ?? CodexStatsWidgetPreviewFactory.selectorImage(for: type, moduleID: moduleID)

            addArrangedSubview(CodexStatsWidgetSettings(
                title: type.statsWidgetType.name(),
                image: image,
                settingsView: settingsView
            ))
        }

        invalidateIntrinsicContentSize()
    }

    @objc private func toggleMergeWidgets(_ sender: NSControl) {
        mergeWidgetsCallback?(controlState(sender))
    }

    private func bindActionTargets(in view: NSView, to target: AnyObject) {
        if let control = view as? NSControl, control.action != nil, !(control is NSPopUpButton) {
            control.target = target
        }

        if let popup = view as? NSPopUpButton {
            popup.menu?.items.forEach { item in
                if item.action != nil {
                    item.target = target
                }
            }
        }

        view.subviews.forEach { bindActionTargets(in: $0, to: target) }
    }
}

private final class CodexStatsEmptySettingsView: NSStackView {
    init(_ message: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        orientation = .vertical
        alignment = .centerX
        edgeInsets = NSEdgeInsets(top: 18, left: 0, bottom: 18, right: 0)

        let label = NSTextField(labelWithString: message)
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabelColor
        addArrangedSubview(label)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class CodexStatsWidgetSettings: NSStackView {
    init(title: String, image: NSImage, settingsView: NSView) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        orientation = .vertical
        spacing = 0

        addArrangedSubview(header(title, image))
        addArrangedSubview(settingsView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func header(_ title: String, _ image: NSImage) -> NSView {
        let container = NSStackView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.orientation = .horizontal
        container.edgeInsets = NSEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)
        container.spacing = 0
        container.distribution = .equalCentering

        let content = NSStackView()
        content.translatesAutoresizingMaskIntoConstraints = false
        content.orientation = .vertical
        content.distribution = .fill
        content.alignment = .centerX
        content.spacing = 0

        let titleField = NSTextField(labelWithString: title)
        titleField.font = NSFont.systemFont(ofSize: 13, weight: .regular)
        titleField.textColor = .textColor

        let imageContainer = NSStackView()
        imageContainer.orientation = .vertical
        imageContainer.alignment = .centerX
        imageContainer.spacing = 0
        imageContainer.wantsLayer = true
        imageContainer.layer?.backgroundColor = NSColor.white.cgColor
        imageContainer.layer?.cornerRadius = 2
        imageContainer.edgeInsets = NSEdgeInsets(top: 2, left: 2, bottom: 2, right: 2)

        let imageView = NSImageView(frame: NSRect(origin: .zero, size: image.size))
        imageView.image = image

        imageContainer.addArrangedSubview(imageView)
        content.addArrangedSubview(imageContainer)
        content.addArrangedSubview(titleField)

        container.addArrangedSubview(NSView())
        container.addArrangedSubview(content)
        container.addArrangedSubview(NSView())

        return container
    }
}

private final class CodexStatsWidgetSelectorPreview: NSStackView {
    private var stateCallback: (_ status: Bool) -> Void = {_ in }

    private let rgbImage: NSImage
    private let grayImage: NSImage
    private let imageView: NSImageView

    private var state: Bool
    private let widget: CodexStatsSelectorWidget

    fileprivate var component: MenuBarDisplayComponentDefinition {
        widget.component
    }

    fileprivate var isActive: Bool {
        state
    }

    fileprivate var position: Int {
        get { Store.shared.int(key: "\(widget.id)_position", defaultValue: widget.defaultPosition) }
        set { Store.shared.set(key: "\(widget.id)_position", value: newValue) }
    }

    fileprivate init(
        widget: CodexStatsSelectorWidget,
        _ callback: @escaping (_ status: Bool) -> Void
    ) {
        self.widget = widget
        self.stateCallback = callback
        self.rgbImage = widget.image
        self.grayImage = grayscaleImage(widget.image) ?? widget.image
        self.imageView = NSImageView(frame: NSRect(origin: .zero, size: widget.image.size))
        self.state = widget.isActive

        super.init(frame: NSRect(x: 0, y: 0, width: 0, height: Constants.Widget.height))

        self.wantsLayer = true
        self.layer?.cornerRadius = 2
        self.layer?.borderColor = NSColor(red: 221/255, green: 221/255, blue: 221/255, alpha: 1).cgColor
        self.layer?.borderWidth = 1
        self.layer?.backgroundColor = NSColor.white.cgColor

        self.identifier = NSUserInterfaceItemIdentifier(rawValue: widget.component.type.rawValue)
        self.setAccessibilityElement(true)
        self.toolTip = widget.component.type.statsWidgetType.name()

        self.orientation = .vertical
        self.distribution = .fill
        self.alignment = .centerY
        self.spacing = 0

        self.imageView.image = widget.isActive ? self.rgbImage : self.grayImage
        self.imageView.alphaValue = widget.isActive ? 1 : 0.75

        self.addArrangedSubview(self.imageView)

        self.addTrackingArea(NSTrackingArea(
            rect: NSRect(
                x: Constants.Widget.spacing,
                y: 0,
                width: self.imageView.frame.width + Constants.Widget.spacing*2,
                height: self.frame.height
            ),
            options: [.activeAlways, .mouseEnteredAndExited, .activeInActiveApp],
            owner: self,
            userInfo: nil
        ))

        NSLayoutConstraint.activate([
            self.widthAnchor.constraint(equalToConstant: self.imageView.frame.width + Constants.Widget.spacing*2),
            self.heightAnchor.constraint(equalToConstant: self.frame.height)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    fileprivate func status(_ newState: Bool) {
        self.state = newState
        self.stateCallback(newState)
        self.imageView.image = newState ? self.rgbImage : self.grayImage
        self.imageView.alphaValue = newState ? 1 : 0.8
    }

    override func mouseEntered(with: NSEvent) {
        NSCursor.pointingHand.set()
        if !self.state {
            self.imageView.image = self.rgbImage
            self.imageView.alphaValue = 0.9
        }
    }

    override func mouseExited(with: NSEvent) {
        NSCursor.arrow.set()
        if !self.state {
            self.imageView.image = self.grayImage
            self.imageView.alphaValue = 0.8
        }
    }
}

private final class CodexStatsViewCopy: CALayer {
    init(_ view: NSView) {
        super.init()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return
        }

        view.cacheDisplay(in: view.bounds, to: bitmap)
        frame = view.frame
        contents = bitmap.cgImage
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private extension MenuBarDisplayWidgetType {
    var statsWidgetType: widget_t {
        switch self {
        case .label:
            return .label
        case .percentText:
            return .percentText
        case .countdownText:
            return .countdownText
        case .twoLineText:
            return .twoLineText
        case .batteryIcon:
            return .batteryIcon
        case .verticalBatteryIcon:
            return .verticalBatteryIcon
        case .ringIcon:
            return .ringIcon
        case .pieIcon:
            return .pieIcon
        case .text:
            return .text
        case .mini:
            return .mini
        case .memory:
            return .memory
        case .batteryDetails:
            return .batteryDetails
        }
    }
}

// MARK: - Stats helper shims

public class SettingsContainerView: NSStackView {
    public init() {
        super.init(frame: NSRect.zero)
        self.translatesAutoresizingMaskIntoConstraints = false
        self.orientation = .vertical
        self.spacing = Constants.Settings.margin
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

public class PreferencesSection: NSStackView {
    private let container: NSStackView = NSStackView()
    private var subtitleField: NSTextField?

    public init(title: String = "", subtitle: String = "", id: String? = nil, _ components: [NSView] = []) {
        super.init(frame: .zero)

        self.orientation = .vertical
        self.spacing = 0
        if let id {
            self.identifier = NSUserInterfaceItemIdentifier(id)
        }

        if title != "" || subtitle != "" {
            self.addHeader(title: title, subtitle: subtitle)
        }

        self.container.orientation = .vertical
        self.container.wantsLayer = true
        self.container.layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.025).cgColor
        self.container.layer?.cornerRadius = Constants.Settings.margin
        self.container.edgeInsets = NSEdgeInsets(
            top: Constants.Settings.margin/1.25,
            left: Constants.Settings.margin,
            bottom: Constants.Settings.margin/1.25,
            right: Constants.Settings.margin
        )
        self.container.spacing = Constants.Settings.margin/1.25
        self.addArrangedSubview(self.container)

        for item in components {
            self.add(item)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func updateLayer() {
        self.container.layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.025).cgColor
    }

    private func addHeader(title: String, subtitle: String) {
        let view = NSStackView()
        view.heightAnchor.constraint(equalToConstant: 26).isActive = true

        let space = NSView()
        space.widthAnchor.constraint(equalToConstant: 4).isActive = true

        let firstField: NSTextField = TextView()
        firstField.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        firstField.stringValue = title

        let secondField: NSTextField = TextView()
        secondField.font = NSFont.systemFont(ofSize: 11, weight: .regular)
        secondField.textColor = .placeholderTextColor
        secondField.stringValue = subtitle
        self.subtitleField = secondField

        view.addArrangedSubview(space)
        view.addArrangedSubview(firstField)
        view.addArrangedSubview(NSView())
        view.addArrangedSubview(secondField)

        self.addArrangedSubview(view)
    }

    public func setSubtitle(_ value: String) {
        self.subtitleField?.stringValue = value
    }

    public func add(_ view: NSView) {
        if !self.container.subviews.isEmpty {
            self.container.addArrangedSubview(PreferencesSeparator())
        }
        self.container.addArrangedSubview(view)
    }

    public func delete(_ id: String) {
        let views = self.container.subviews
        views.enumerated().forEach { (i, v) in
            guard v.identifier?.rawValue == id else { return }
            if self.container.subviews.indices.contains(i-1) {
                let prev = self.container.subviews[i-1]
                if prev.identifier?.rawValue == "PreferencesSeparator" {
                    prev.removeFromSuperview()
                }
            }
            v.removeFromSuperview()
        }
    }

    public func contains(_ id: String) -> Bool {
        self.container.subviews.contains(where: { $0.identifier?.rawValue == id })
    }

    public func setRowVisibility(_ at: Int, newState: Bool) {
        if at == 0 {
            self.container.subviews[0].isHidden = !newState
            if self.container.subviews.count > 1 {
                self.container.subviews[1].isHidden = !newState
            }
            return
        }
        for i in self.container.subviews.indices where i/2 == at && Double(i).remainder(dividingBy: 2) == 0 {
            self.container.subviews[i-1].isHidden = !newState
            self.container.subviews[i].isHidden = !newState
        }
    }

    public func setRowVisibility(_ id: String, newState: Bool) {
        guard let at = self.container.subviews.firstIndex(where: { $0.identifier?.rawValue == id }) else { return }
        self.setRowVisibility(at/2, newState: newState)
    }

    public func setRowVisibility(_ row: PreferencesRow, newState: Bool) {
        guard let at = self.container.subviews.firstIndex(where: { $0 == row }) else { return }
        self.setRowVisibility(at/2, newState: newState)
    }

    public func findRow(_ id: String) -> PreferencesRow? {
        let rows: [PreferencesRow] = self.container.subviews.filter({ $0 is PreferencesRow }).compactMap({ $0 as? PreferencesRow })
        return rows.first(where: { $0.identifier?.rawValue == id })
    }
}

private class PreferencesSeparator: NSView {
    public init() {
        super.init(frame: .zero)
        self.wantsLayer = true
        self.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.05).cgColor
        self.heightAnchor.constraint(equalToConstant: 1).isActive = true
        self.identifier = NSUserInterfaceItemIdentifier("PreferencesSeparator")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func updateLayer() {
        self.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.05).cgColor
    }
}

public class PreferencesRow: NSStackView {
    private var helpCallback: (() -> Void)?

    public init(_ title: String? = nil, _ description: String? = nil, id: String? = nil, component: NSView, help: (() -> Void)? = nil) {
        self.helpCallback = help

        super.init(frame: .zero)

        self.orientation = .horizontal
        self.distribution = .fill
        self.alignment = .centerY
        self.edgeInsets = NSEdgeInsets(top: Constants.Settings.margin/2, left: 0, bottom: (Constants.Settings.margin/2) - 1, right: 0)
        self.spacing = 0
        if let id {
            self.identifier = NSUserInterfaceItemIdentifier(id)
        }

        self.addArrangedSubview(self.text(title, description))
        if help != nil {
            let helpBtn = NSButton()
            helpBtn.bezelStyle = .helpButton
            helpBtn.controlSize = .small
            helpBtn.title = ""
            helpBtn.action = #selector(self.help)
            helpBtn.target = self
            let space = NSView()
            space.widthAnchor.constraint(equalToConstant: 5).isActive = true
            self.addArrangedSubview(space)
            self.addArrangedSubview(helpBtn)
        }
        self.addArrangedSubview(NSView())
        self.addArrangedSubview(component)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func replaceComponent(with view: NSView) {
        self.subviews.removeLast()
        self.addArrangedSubview(view)
    }

    fileprivate func text(_ title: String? = nil, _ description: String? = nil) -> NSView {
        let view: NSStackView = NSStackView()
        view.orientation = .vertical
        view.spacing = 0

        if let title {
            let field: NSTextField = TextView()
            field.font = NSFont.systemFont(ofSize: 12, weight: .regular)
            field.stringValue = title
            view.addArrangedSubview(field)
        }

        if let description {
            let field: NSTextField = TextView()
            field.font = NSFont.systemFont(ofSize: 12, weight: .regular)
            field.textColor = .secondaryLabelColor
            field.stringValue = description
            view.addArrangedSubview(field)
            view.addArrangedSubview(NSView())
            view.alignment = .leading
        }

        return view
    }

    @objc private func help() {
        self.helpCallback?()
    }
}

public class TextView: NSTextField {
    public override init(frame: NSRect = .zero) {
        super.init(frame: frame)

        self.isEditable = false
        self.isSelectable = false
        self.isBezeled = false
        self.wantsLayer = true
        self.textColor = .labelColor
        self.backgroundColor = .clear
        self.canDrawSubviewsIntoLayer = true
        self.alignment = .natural
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

public func localizedString(_ key: String) -> String {
    key
}

public func switchView(action: Selector, state: Bool) -> NSView {
    let view = NSSwitch()
    view.heightAnchor.constraint(equalToConstant: 25).isActive = true
    view.controlSize = .mini
    view.state = state ? .on : .off
    view.action = action
    return view
}

public func toggleNSControlState(_ control: NSControl?, state: NSControl.StateValue) {
    if #available(macOS 10.15, *) {
        if let checkbox = control as? NSSwitch {
            checkbox.state = state
        }
    } else {
        if let checkbox = control as? NSButton {
            checkbox.state = state
        }
    }
}

public func colorSelectView(action: Selector, items: [SColor], selected: String) -> NSView {
    let view = NSPopUpButton()
    for item in items {
        let menuItem = NSMenuItem(title: item.value, action: action, keyEquivalent: "")
        menuItem.representedObject = item.key
        view.menu?.addItem(menuItem)
    }
    view.selectItem(withTitle: items.first(where: { $0.key == selected })?.value ?? "")
    return view
}

public func selectView(action: Selector, items: [KeyValue_t], selected: String) -> NSView {
    let view = NSPopUpButton()
    for item in items {
        let menuItem = NSMenuItem(title: item.value, action: action, keyEquivalent: "")
        menuItem.representedObject = item.key
        view.menu?.addItem(menuItem)
    }
    view.selectItem(withTitle: items.first(where: { $0.key == selected })?.value ?? "")
    return view
}

public func controlState(_ sender: NSControl) -> Bool {
    var state: NSControl.StateValue

    if #available(macOS 10.15, *) {
        state = sender is NSSwitch ? (sender as! NSSwitch).state : .off
    } else {
        state = sender is NSButton ? (sender as! NSButton).state : .off
    }

    return state == .on
}

internal func grayscaleImage(_ image: NSImage) -> NSImage? {
    guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        return nil
    }
    let bitmap = NSBitmapImageRep(cgImage: cgImage)

    guard let grayscale = bitmap.converting(to: .genericGray, renderingIntent: .default) else {
        return nil
    }
    let greyImage = NSImage(size: image.size)
    greyImage.addRepresentation(grayscale)

    return greyImage
}

private extension String {
    func widthOfString(usingFont font: NSFont) -> CGFloat {
        (self as NSString).size(withAttributes: [.font: font]).width
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }

    func usageColor(zones: colorZones = (0.6, 0.8), reversed: Bool = false) -> NSColor {
        let firstColor: NSColor = NSColor.systemBlue
        let secondColor: NSColor = NSColor.orange
        let thirdColor: NSColor = NSColor.red

        if reversed {
            switch self {
            case 0...zones.orange:
                return thirdColor
            case zones.orange...zones.red:
                return secondColor
            default:
                return firstColor
            }
        } else {
            switch self {
            case 0...zones.orange:
                return firstColor
            case zones.orange...zones.red:
                return secondColor
            default:
                return thirdColor
            }
        }
    }

    func batteryColor(color: Bool = false, lowPowerMode: Bool? = nil) -> NSColor {
        if let mode = lowPowerMode, mode {
            return NSColor.systemOrange
        }

        switch self {
        case 0.2...0.4:
            if !color {
                return NSColor.textColor
            }
            return NSColor.systemOrange
        case 0.4...1:
            if self == 1 {
                return NSColor.textColor
            }
            if !color {
                return NSColor.textColor
            }
            return NSColor.systemGreen
        default:
            return NSColor.systemRed
        }
    }

    func secondsToHoursMinutesSeconds() -> (Int, Int) {
        let mins = (self.truncatingRemainder(dividingBy: 3600)) / 60
        return (Int(self / 3600), Int(mins))
    }

    func printSecondsToHoursMinutesSeconds(short: Bool = false) -> String {
        let (h, m) = self.secondsToHoursMinutesSeconds()

        if self == 0 || h < 0 || m < 0 {
            return CodexQuotaDisplayText.missingValue
        }

        let minutes = m > 9 ? "\(m)" : "0\(m)"

        if short {
            return "\(h):\(minutes)"
        }

        if h == 0 {
            return "\(minutes)min"
        } else if m == 0 {
            return "\(h)h"
        }

        return "\(h)h \(minutes)min"
    }
}

private extension CGFloat {
    func roundedUpToNearestTen() -> CGFloat {
        return ceil(self / 10) * 10
    }
}

private extension NSColor {
    convenience init?(hex: String) {
        var hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if hex.count == 6 {
            hex += "FF"
        }
        guard hex.count == 8, let value = UInt64(hex, radix: 16) else {
            return nil
        }
        let red = CGFloat((value & 0xFF00_0000) >> 24) / 255
        let green = CGFloat((value & 0x00FF_0000) >> 16) / 255
        let blue = CGFloat((value & 0x0000_FF00) >> 8) / 255
        let alpha = CGFloat(value & 0x0000_00FF) / 255
        self.init(deviceRed: red, green: green, blue: blue, alpha: alpha)
    }

    var hexString: String {
        guard let color = self.usingColorSpace(.deviceRGB) else {
            return "#000000FF"
        }

        let red = Int((color.redComponent * 255).rounded())
        let green = Int((color.greenComponent * 255).rounded())
        let blue = Int((color.blueComponent * 255).rounded())
        let alpha = Int((color.alphaComponent * 255).rounded())
        return String(format: "#%02X%02X%02X%02X", red, green, blue, alpha)
    }
}
