import AppKit
import SwiftUI

struct CodexPanelMaterialBackground: NSViewRepresentable {
    var cornerRadius: CGFloat = 0
    var state: NSVisualEffectView.State = .active
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var tintColor: NSColor?
    var usesGlassEffect = true

    func makeNSView(context: Context) -> CodexPanelMaterialBackgroundView {
        let view = CodexPanelMaterialBackgroundView()
        view.cornerRadius = cornerRadius
        view.visualEffectState = state
        view.visualEffectBlendingMode = blendingMode
        view.tintColor = tintColor
        view.usesGlassEffect = usesGlassEffect
        return view
    }

    func updateNSView(_ nsView: CodexPanelMaterialBackgroundView, context: Context) {
        nsView.cornerRadius = cornerRadius
        nsView.visualEffectState = state
        nsView.visualEffectBlendingMode = blendingMode
        nsView.tintColor = tintColor
        nsView.usesGlassEffect = usesGlassEffect
    }
}

final class CodexPanelMaterialBackgroundView: NSView {
    var cornerRadius: CGFloat = 0 {
        didSet {
            applyCornerRadius()
        }
    }

    var visualEffectState: NSVisualEffectView.State = .active {
        didSet {
            visualEffectView?.state = visualEffectState
        }
    }

    var visualEffectBlendingMode: NSVisualEffectView.BlendingMode = .behindWindow {
        didSet {
            visualEffectView?.blendingMode = visualEffectBlendingMode
        }
    }

    var tintColor: NSColor? {
        didSet {
            applyTintColor()
        }
    }

    var usesGlassEffect = true {
        didSet {
            guard oldValue != usesGlassEffect else {
                return
            }

            replaceMaterialView()
        }
    }

    private weak var visualEffectView: NSVisualEffectView?
    private weak var glassEffectView: NSView?
    private weak var materialView: NSView?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        wantsLayer = true
        installMaterialView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)

        wantsLayer = true
        installMaterialView()
    }

    override func layout() {
        super.layout()

        materialView?.frame = bounds
        applyCornerRadius()
    }

    private func installMaterialView() {
        let view = makeMaterialView()
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        materialView = view
    }

    private func replaceMaterialView() {
        materialView?.removeFromSuperview()
        visualEffectView = nil
        glassEffectView = nil
        installMaterialView()
        applyCornerRadius()
        applyTintColor()
    }

    private func makeMaterialView() -> NSView {
        if usesGlassEffect, #available(macOS 26.0, *) {
            let view = NSGlassEffectView(frame: bounds)
            view.style = .regular
            view.cornerRadius = cornerRadius
            view.tintColor = tintColor
            glassEffectView = view
            return view
        }

        let view = NSVisualEffectView(frame: bounds)
        view.material = .popover
        view.blendingMode = visualEffectBlendingMode
        view.state = visualEffectState
        view.wantsLayer = true
        visualEffectView = view
        return view
    }

    private func applyCornerRadius() {
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = cornerRadius > 0

        materialView?.layer?.cornerRadius = cornerRadius
        materialView?.layer?.cornerCurve = .continuous
        materialView?.layer?.masksToBounds = cornerRadius > 0

        if #available(macOS 26.0, *) {
            (glassEffectView as? NSGlassEffectView)?.cornerRadius = cornerRadius
        }
    }

    private func applyTintColor() {
        if #available(macOS 26.0, *) {
            (glassEffectView as? NSGlassEffectView)?.tintColor = tintColor
        }
    }
}
