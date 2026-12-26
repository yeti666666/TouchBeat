import AppKit
import Darwin
import Foundation
import ObjectiveC.runtime
import IOKit.pwr_mgt
import ServiceManagement

let itemID = NSTouchBarItem.Identifier("local.touchbeat.led")
let trayItemID = "local.touchbeat.tray"
let defaults = UserDefaults.standard
defaults.register(defaults: ["enabled": true, "global": true, "source": "system", "sensitivity": 1.0, "bass": 1.0, "segments": 120, "brightness": 1.0, "release": 0.19, "peak": false, "awake": false, "micGate": 0.006, "displayMode": "waveform", "style": "rainbow", "waveStyle": "rgb", "fullWidth": true, "beatMode": "dynamic", "trayButton": true, "animationFPS": 60])

// Control Strip (常驻栏) item relies on undocumented AppKit / DFRFoundation SPI.
let addTraySelector = NSSelectorFromString("addSystemTrayItem:")
let removeTraySelector = NSSelectorFromString("removeSystemTrayItem:")
func modifySystemTrayItem(_ item: NSTouchBarItem, add: Bool) {
    let selector = add ? addTraySelector : removeTraySelector
    guard let method = class_getClassMethod(NSTouchBarItem.self, selector) else { return }
    typealias Fn = @convention(c) (AnyClass, Selector, NSTouchBarItem) -> Void
    unsafeBitCast(method_getImplementation(method), to: Fn.self)(NSTouchBarItem.self, selector, item)
}
func setControlStripPresence(_ identifier: String, _ present: Bool) {
    guard let handle = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW),
          let symbol = dlsym(handle, "DFRElementSetControlStripPresenceForIdentifier") else { return }
    typealias Fn = @convention(c) (NSString, Bool) -> Void
    unsafeBitCast(symbol, to: Fn.self)(identifier as NSString, present)
}
// Hide the system close box (the × at the far left of the full-width bar).
func setSystemModalCloseBoxVisible(_ visible: Bool) {
    guard let handle = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW),
          let symbol = dlsym(handle, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
    typealias Fn = @convention(c) (Bool) -> Void
    unsafeBitCast(symbol, to: Fn.self)(visible)
}
// Small 6-bar spectrum icon modelled on the system Live Activity waveform.
// Idle profile matches the system static glyph: symmetric bell 0.33 / 0.67 / 1 / 1 / 0.67 / 0.33.
let liveWaveBase: [CGFloat] = [0.33, 0.67, 0.96, 0.96, 0.67, 0.33]
let idleWaveLevels: [CGFloat] = [0.33, 0.67, 1.0, 1.0, 0.67, 0.33]
func makeWaveIcon(levels: [CGFloat], size: NSSize = NSSize(width: 18, height: 15)) -> NSImage {
    let img = NSImage(size: size)
    img.lockFocus()
    NSColor.white.setFill()
    let n = max(1, levels.count)
    let barWidth: CGFloat = 2.0
    let gap: CGFloat = 0.9
    let total = CGFloat(n) * barWidth + CGFloat(n - 1) * gap
    let x0 = (size.width - total) / 2
    let minHeight: CGFloat = 2.2
    for (i, raw) in levels.enumerated() {
        let level = max(0, min(1, raw))
        let h = minHeight + (size.height - minHeight) * level
        let x = x0 + CGFloat(i) * (barWidth + gap)
        let y = (size.height - h) / 2
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: barWidth, height: h), xRadius: barWidth / 2, yRadius: barWidth / 2).fill()
    }
    img.unlockFocus()
    img.isTemplate = true
    return img
}

func displayMode() -> String {
    if defaults.string(forKey: "style") == "spectrum" {
        defaults.set("waveform", forKey: "displayMode")
        defaults.set("rainbow", forKey: "style")
    }
    let mode = defaults.string(forKey: "displayMode") ?? "waveform"
    return StyleCatalog.modeOrder.contains { $0.0 == mode } ? mode : "waveform"
}

func modePaletteID(_ mode: String) -> String {
    let saved = defaults.dictionary(forKey: "modePalette") as? [String: String] ?? [:]
    if let id = saved[mode], StyleCatalog.paletteList(mode).contains(where: { $0.1 == id }) { return id }
    return StyleCatalog.defaultPalette[mode] ?? ""
}

final class LEDView: NSView {
    var level: Float = 0
    var peak: Float = 0
    var count = 120
    var brightness: CGFloat = 1
    var showPeak = false
    var style = "rainbow"
    var waveStyle = "rgb"
    var mode = "waveform"
    var modePalette = ""
    let fx = StyleFX()
    let extendedFX = ExtendedStyleFX()
    static let wavePalettes: [(String, String)] = [("霓虹七彩", "rgb"), ("赛博青粉", "cyber"), ("冰川蓝", "ice"), ("熔金落日", "sunset"), ("糖果粉紫", "candy"), ("冷白极简", "mono"), ("青柠绿", "lime")]
    private static func hsv(_ h: CGFloat, _ s: CGFloat, _ v: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
        let h6 = (h.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1) * 6
        let i = Int(h6), f = h6 - CGFloat(i)
        let p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
        switch i % 6 {
        case 0: return (v, t, p)
        case 1: return (q, v, p)
        case 2: return (p, v, t)
        case 3: return (p, q, v)
        case 4: return (t, p, v)
        default: return (v, p, q)
        }
    }
    private static func blend(_ a: (CGFloat, CGFloat, CGFloat), _ b: (CGFloat, CGFloat, CGFloat), _ t: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
        (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
    }
    static func waveRGB(_ id: String, _ x: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
        let x = min(1, max(0, x))
        func stops(_ pts: [(CGFloat, (CGFloat, CGFloat, CGFloat))]) -> (CGFloat, CGFloat, CGFloat) {
            for i in 0..<(pts.count - 1) where x <= pts[i + 1].0 {
                let span = max(0.0001, pts[i + 1].0 - pts[i].0)
                return blend(pts[i].1, pts[i + 1].1, (x - pts[i].0) / span)
            }
            return pts.last!.1
        }
        switch id {
        case "rgb": return hsv(0.94 * x, 0.95, 1)
        case "cyber": return stops([(0, (0.00, 0.94, 1.00)), (0.5, (0.40, 0.22, 1.00)), (1, (1.00, 0.18, 0.58))])
        case "ice": return stops([(0, (0.08, 0.34, 1.00)), (0.5, (0.22, 0.82, 1.00)), (1, (0.84, 0.97, 1.00))])
        case "sunset": return stops([(0, (1.00, 0.64, 0.10)), (0.5, (1.00, 0.27, 0.34)), (1, (0.74, 0.17, 0.76))])
        case "candy": return stops([(0, (1.00, 0.42, 0.78)), (0.5, (0.74, 0.42, 1.00)), (1, (0.40, 0.62, 1.00))])
        case "mono": return (0.90, 0.95, 1.00)
        default: return hsv(0.40 - 0.09 * x, 0.80, 1)
        }
    }
    var bands: [Float] = []
    var ripple: CGFloat = -1
    var rippleStrength: CGFloat = 0
    var flameStrength: CGFloat = 0
    private(set) var preferredWidth: CGFloat = 621
    override var intrinsicContentSize: NSSize { NSSize(width: preferredWidth, height: 30) }
    func useWidth(_ width: CGFloat) {
        guard width >= 200, width <= 1400, abs(width - preferredWidth) > 0.5 else { return }
        preferredWidth = width
        invalidateIntrinsicContentSize()
        setFrameSize(NSSize(width: width, height: frame.height))
        needsDisplay = true
    }
    func fitAvailableWidth() {
        var ancestor = superview
        while let current = ancestor {
            if String(describing: type(of: current)) == "NSTouchBarView" {
                useWidth(current.bounds.width)
                return
            }
            ancestor = current.superview
        }
    }
    private var cached: NSImage?
    private var cacheKey = ""
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill(); bounds.fill()
        guard count > 0, bounds.width > 0 else { return }
        let contentWidth = bounds.width
        if mode == "waveform" {
            let bars = max(16, min(64, count / 3))
            let slot = contentWidth / CGFloat(bars)
            let barWidth = max(1.5, slot * 0.52)
            let radius = barWidth / 2
            for i in 0..<bars {
                let pos = Float(i) / Float(max(1, bars - 1)) * Float(max(1, bands.count - 1))
                let lo = Int(pos), hi = min(max(0, bands.count - 1), lo + 1)
                let f = pos - Float(lo)
                let energy = bands.isEmpty ? 0 : bands[lo] * (1 - f) + bands[hi] * f
                let x = CGFloat(i) * slot + (slot - barWidth) / 2
                let h = max(1.5, CGFloat(energy) * bounds.height * 0.90)
                let y = (bounds.height - h) / 2
                let xRatio = CGFloat(i) / CGFloat(max(1, bars - 1))
                let rgb = LEDView.waveRGB(waveStyle, xRatio)
                let glow = (waveStyle == "mono" ? 0.42 + 0.58 * CGFloat(energy) : 0.68 + 0.32 * CGFloat(energy)) * brightness
                NSColor(calibratedRed: min(1, rgb.0 * glow), green: min(1, rgb.1 * glow), blue: min(1, rgb.2 * glow), alpha: 1).setFill()
                NSBezierPath(roundedRect: NSRect(x: x, y: y, width: barWidth, height: h), xRadius: radius, yRadius: radius).fill()
            }
            return
        }
        if mode != "marquee" {
            if ExtendedStyleFX.modes.contains(mode) {
                ExtendedStyleRenderer.draw(mode: mode, palette: modePalette, fx: extendedFX, in: bounds, brightness: brightness)
            } else {
                StyleRenderer.draw(mode: mode, palette: modePalette, fx: fx, in: bounds, brightness: brightness)
            }
            return
        }
        let scale = window?.backingScaleFactor ?? 2
        let contentSize = NSSize(width: contentWidth, height: bounds.height)
        let key = "\(bounds.size)-\(count)-\(brightness)-\(scale)-\(style)"
        if key != cacheKey {
            cacheKey = key
            let image = NSImage(size: contentSize)
            image.lockFocus()
            let cellWidth = contentWidth / CGFloat(count)
            let pixel = 1.0 / scale
            for i in 0..<count {
                let x = CGFloat(i) / CGFloat(max(1, count-1))
                let hue: CGFloat, saturation: CGFloat, value: CGFloat
                switch style {
                case "water": hue = 0.60 - x * 0.11; saturation = 0.82; value = 0.80 + x * 0.12
                case "fire": hue = 0.015 + x * 0.12; saturation = 0.93; value = 0.76 + x * 0.17
                case "aurora": hue = 0.43 + x * 0.34; saturation = 0.68; value = 0.82
                case "sunset": hue = 0.91 + x * 0.16; saturation = 0.62; value = 0.78
                case "mistBlue": hue = 0.58; saturation = 0.42; value = 0.48
                case "sage": hue = 0.37; saturation = 0.36; value = 0.46
                case "lavender": hue = 0.77; saturation = 0.32; value = 0.49
                case "amber": hue = 0.10; saturation = 0.46; value = 0.48
                case "rose": hue = 0.97; saturation = 0.35; value = 0.48
                default: hue = x * 0.78; saturation = 1; value = 1
                }
                NSColor(calibratedHue: hue.truncatingRemainder(dividingBy: 1), saturation: saturation, brightness: value * brightness, alpha: 1).setFill()
                let rect = NSRect(x: CGFloat(i)*cellWidth + pixel/2, y: 0, width: max(0, cellWidth-pixel), height: bounds.height)
                NSBezierPath(roundedRect: rect, xRadius: 0.7, yRadius: 0.7).fill()
            }
            image.unlockFocus()
            cached = image
        }
        guard let image = cached else { return }
        let cellWidth = contentWidth / CGFloat(count)
        let lit = min(count, max(0, Int(ceil(CGFloat(level) * CGFloat(count)))))
        let peakIndex = min(count-1, max(0, Int(CGFloat(peak) * CGFloat(count)) - 1))
        guard lit > 0 || (showPeak && peak > 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        let clip = NSBezierPath()
        if style == "water" || style == "fire" {
            let pixel = 1.0 / scale
            for i in 0..<count where i < lit || (showPeak && peak > 0 && i == peakIndex) {
                let rect = NSRect(x: CGFloat(i)*cellWidth + pixel/2, y: 0, width: max(0, cellWidth-pixel), height: bounds.height)
                clip.appendRoundedRect(rect, xRadius: 0.7, yRadius: 0.7)
            }
        } else {
            if lit > 0 { clip.appendRect(NSRect(x: 0, y: 0, width: CGFloat(lit) * cellWidth, height: bounds.height)) }
            if showPeak && peak > 0 { clip.appendRect(NSRect(x: CGFloat(peakIndex) * cellWidth, y: 0, width: cellWidth, height: bounds.height)) }
        }
        clip.addClip()
        image.draw(in: NSRect(origin: .zero, size: contentSize))
        if style == "water" && ripple >= 0 && ripple <= 1 && rippleStrength > 0.01 {
            let center = ripple * contentWidth
            let width: CGFloat = min(62, contentWidth * 0.12)
            let rect = NSRect(x: center-width/2, y: 0, width: width, height: bounds.height)
            let transparent = NSColor.white.withAlphaComponent(0)
            let highlight = NSColor.white.withAlphaComponent(0.42 * rippleStrength * brightness)
            NSGradient(colors: [transparent, highlight, transparent])?.draw(in: rect, angle: 0)
        }
        if style == "fire" && flameStrength > 0.01 {
            let warm = NSColor(calibratedRed: 1, green: 0.48, blue: 0.08, alpha: 0.22 * flameStrength * brightness)
            warm.setFill(); bounds.fill(using: .screen)
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}

final class App: NSObject, NSApplicationDelegate, NSTouchBarDelegate, NSMenuDelegate {
    let bar = NSTouchBar()
    let capture = Capture()
    let meter = Meter()
    let view = LEDView(frame: NSRect(x: 0, y: 0, width: 621, height: 30))
    var status: NSStatusItem!
    var timer: Timer?
    var presented = false
    var presentedAt: TimeInterval = 0
    var previous = ProcessInfo.processInfo.systemUptime
    var lastRender = ""
    var previousKick: Float = 0
    var rippleStart: TimeInterval = -10
    var rippleAmplitude: Float = 0
    var lastSound: TimeInterval = -100
    var nextLayoutCheck: TimeInterval = 0
    var assertion: IOPMAssertionID = 0
    var warning: String?
    var trayItem: NSTouchBarItem?
    var trayButton: NSButton?
    var trayShownOn: Bool?
    var iconBars = [CGFloat](repeating: 0, count: 6)
    var iconKey = ""
    var iconUpdatedAt: TimeInterval = 0
    var lastAnimPaint: TimeInterval = 0
    var lastMode = ""
    var scopeCollectionActive = false
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let savedMode = defaults.string(forKey: "beatMode"), !["dynamic", "bass"].contains(savedMode) {
            defaults.set("dynamic", forKey: "beatMode")
        }
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = makeWaveIcon(levels: idleWaveLevels)
        status.button?.toolTip = "TouchBeat 拾音灯"
        status.button?.appearsDisabled = !defaults.bool(forKey: "enabled")
        let menu = NSMenu(); menu.delegate = self; status.menu = menu
        bar.delegate = self; bar.defaultItemIdentifiers = [itemID]
        capture.onError = { [weak self] text in DispatchQueue.main.async { self?.warning = text } }
        // The close-box flag must be set before the first bar is presented, otherwise TouchBarServer keeps the × until relaunch.
        setSystemModalCloseBoxVisible(false)
        for delay in [0.3, 1.2] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { setSystemModalCloseBoxVisible(false) }
        }
        if defaults.bool(forKey: "enabled") { start() }
        timer = Timer.scheduledTimer(timeInterval: 1.0/60, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer!, forMode: .common)
        if defaults.bool(forKey: "trayButton") { scheduleTrayAttach() }
    }
    // Attaching during launch can deadlock with TouchBarServer, so delay and retry.
    func scheduleTrayAttach() {
        for delay in [1.0, 3.0, 8.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.attachTrayItem() }
        }
    }
    func attachTrayItem() {
        guard defaults.bool(forKey: "trayButton"), class_getClassMethod(NSTouchBarItem.self, addTraySelector) != nil else { return }
        if let old = trayItem { modifySystemTrayItem(old, add: false); trayItem = nil }
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 36, height: 30))
        button.title = ""
        button.setButtonType(.momentaryChange)
        button.isBordered = true
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.imagePosition = .imageOnly
        button.focusRingType = .none
        button.target = self
        button.action = #selector(trayTapped(_:))
        // Keep the same waveform spectrum logo as the menu bar, never a power glyph.
        button.image = makeWaveIcon(levels: idleWaveLevels)
        button.toolTip = "TouchBeat 拾音灯开关"
        let item = NSCustomTouchBarItem(identifier: NSTouchBarItem.Identifier(trayItemID))
        item.view = button
        let prioritySelector = NSSelectorFromString("setVisibilityPriority:")
        if item.responds(to: prioritySelector) { item.perform(prioritySelector, with: NSNumber(value: 1000)) }
        trayButton = button
        trayItem = item
        trayShownOn = nil
        modifySystemTrayItem(item, add: true)
        setControlStripPresence(trayItemID, true)
        updateTrayButton()
    }
    func detachTrayItem() {
        if let old = trayItem { modifySystemTrayItem(old, add: false) }
        setControlStripPresence(trayItemID, false)
        trayItem = nil
        trayButton = nil
        trayShownOn = nil
    }
    func updateTrayButton() {
        let on = defaults.bool(forKey: "enabled")
        status.button?.appearsDisabled = !on
        guard let button = trayButton else { return }
        guard trayShownOn != on else { return }
        trayShownOn = on
        // On: bright white. Off: dimmed gray. Both use the same spectrum logo, no red power look.
        button.contentTintColor = on ? NSColor(calibratedWhite: 0.95, alpha: 1) : NSColor(calibratedWhite: 0.55, alpha: 1)
        button.alphaValue = on ? 1.0 : 0.55
        if !on {
            let idle = makeWaveIcon(levels: idleWaveLevels)
            status.button?.image = idle
            button.image = idle
            iconKey = ""
        }
    }
    // Both the menu bar item and the Control Strip button beat with the live spectrum and kick.
    func updateWaveIcons(now: TimeInterval, kick: Float, metrics: Metrics) {
        guard defaults.bool(forKey: "enabled") else { return }
        guard now - iconUpdatedAt >= 0.045 else { return }
        iconUpdatedAt = now
        let bands = metrics.bands
        let ranges: [(Int, Int)] = [(0, 3), (4, 8), (9, 13), (14, 19), (20, 25), (26, 31)]
        var target = [CGFloat](repeating: 0, count: 6)
        for (i, range) in ranges.enumerated() {
            var strongest: Float = 0
            if !bands.isEmpty {
                for j in range.0...range.1 where j < bands.count { strongest = max(strongest, bands[j]) }
            }
            target[i] = CGFloat(min(1, strongest * 1.15))
        }
        for i in 0..<iconBars.count {
            let t = target[i]
            iconBars[i] += (t - iconBars[i]) * (t > iconBars[i] ? 0.60 : 0.25)
        }
        // Wide swing: quiet bars shrink to ~0.3 of their base, loud passages push them near full height, kick punches the left bars.
        let pulse = CGFloat(min(1, kick))
        let kickWeight: [CGFloat] = [0.42, 0.30, 0.16, 0.07, 0.02, 0.0]
        let levels = (0..<6).map { i -> CGFloat in
            let base = liveWaveBase[i]
            let drive: CGFloat = 0.30 + 0.68 * iconBars[i]
            return min(1, max(0.06, base * drive + pulse * kickWeight[i]))
        }
        let key = levels.map { String(Int($0 * 32)) }.joined(separator: ",")
        guard key != iconKey else { return }
        iconKey = key
        let img = makeWaveIcon(levels: levels)
        status.button?.image = img
        trayButton?.image = img
    }
    @objc func trayTapped(_ sender: Any?) {
        if defaults.bool(forKey: "enabled") {
            defaults.set(false, forKey: "enabled")
            stop()
        } else {
            defaults.set(true, forKey: "enabled")
            start()
        }
        updateTrayButton()
    }
    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == itemID else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier); item.view = view; return item
    }
    func present() {
        guard !presented else { return }
        setSystemModalCloseBoxVisible(false)
        let fullSelector = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        if defaults.bool(forKey: "fullWidth"), let method = class_getClassMethod(NSTouchBar.self, fullSelector) {
            typealias FullFn = @convention(c) (AnyClass, Selector, NSTouchBar, Int, NSString?) -> Void
            unsafeBitCast(method_getImplementation(method), to: FullFn.self)(NSTouchBar.self, fullSelector, bar, 1, nil)
        } else {
            if defaults.bool(forKey: "fullWidth") { warning = "当前系统不支持全宽模式，已使用普通布局" }
            let sel = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
            guard let method = class_getClassMethod(NSTouchBar.self, sel) else { warning = "当前系统不支持全局 Touch Bar 接口"; return }
            typealias Fn = @convention(c) (AnyClass, Selector, NSTouchBar, NSString?) -> Void
            unsafeBitCast(method_getImplementation(method), to: Fn.self)(NSTouchBar.self, sel, bar, nil)
        }
        presented = true
        presentedAt = ProcessInfo.processInfo.systemUptime
        nextLayoutCheck = 0
    }
    func dismiss() {
        let sel = NSSelectorFromString("dismissSystemModalTouchBar:")
        guard presented, let method = class_getClassMethod(NSTouchBar.self, sel) else { return }
        typealias Fn = @convention(c) (AnyClass, Selector, NSTouchBar) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(NSTouchBar.self, sel, bar)
        presented = false
    }
    func start() {
        warning = nil
        if defaults.bool(forKey: "global") { present() }
        let source = defaults.string(forKey: "source") ?? "system"
        if source == "system" { capture.system() } else { capture.microphone(uid: source) }
    }
    func stop() { capture.stop(); dismiss(); releaseAwake(); view.level = 0 }
    func releaseAwake() { if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 } }
    @objc func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        updateTrayButton()
        if presented && now - presentedAt > 0.9 && !bar.isVisible && view.window == nil {
            // The system close button dismissed the bar behind our back: treat it as powering off so the menu stays in sync.
            presented = false
            if defaults.bool(forKey: "enabled") {
                defaults.set(false, forKey: "enabled")
                capture.stop(); releaseAwake(); view.level = 0
            }
        }
        if presented && now >= nextLayoutCheck {
            view.fitAvailableWidth()
            nextLayoutCheck = now + 0.5
            setSystemModalCloseBoxVisible(false)
        }
        let dt = Float(min(0.1, max(0.001, now - previous))); previous = now
        let uiMode = displayMode()
        let wantsScope = uiMode == "scope" && defaults.bool(forKey: "enabled")
        if wantsScope != scopeCollectionActive {
            capture.analyzer.setScopeEnabled(wantsScope)
            scopeCollectionActive = wantsScope
        }
        let metrics = capture.analyzer.latest()
        let mode = defaults.string(forKey: "beatMode") ?? "dynamic"
        let kick = now - metrics.timestamp < 0.25 ? metrics.pulse(mode: mode, bassBoost: defaults.float(forKey: "bass")) : 0
        if kick > 0.16 && previousKick <= 0.16 { rippleStart = now; rippleAmplitude = kick }
        previousKick = kick
        updateWaveIcons(now: now, kick: kick, metrics: metrics)
        meter.update(metrics: metrics, now: now, dt: dt, sensitivity: defaults.float(forKey: "sensitivity"), bassBoost: defaults.float(forKey: "bass"), release: defaults.float(forKey: "release"), noiseGate: defaults.string(forKey: "source") == "system" ? 0.0012 : defaults.float(forKey: "micGate"), beatMode: mode)
        view.count = defaults.integer(forKey: "segments"); view.brightness = CGFloat(defaults.float(forKey: "brightness")); view.showPeak = defaults.bool(forKey: "peak")
        view.peak = meter.peak; view.level = meter.value
        if uiMode != lastMode {
            lastMode = uiMode; lastRender = ""; view.needsDisplay = true
            view.extendedFX.activate("")
        }
        view.mode = uiMode
        view.modePalette = modePaletteID(uiMode)
        view.style = defaults.string(forKey: "style") ?? "rainbow"
        view.waveStyle = defaults.string(forKey: "waveStyle") ?? "rgb"
        view.bands = metrics.bands
        let animated = StyleCatalog.isNew(uiMode)
        if animated {
            if ExtendedStyleFX.modes.contains(uiMode) {
                view.extendedFX.activate(uiMode)
                let fresh = defaults.bool(forKey: "enabled") && now - metrics.timestamp < 0.25
                view.extendedFX.update(dt: Double(dt), metrics: metrics, fresh: fresh, level: meter.value, kick: kick)
            } else {
                view.fx.activate(uiMode)
                view.fx.update(dt: Double(dt), bands: metrics.bands, kick: kick, level: meter.value, size: view.bounds.size)
            }
        }
        let elapsed = now - rippleStart
        view.ripple = elapsed >= 0 && elapsed < 0.65 ? CGFloat(elapsed / 0.65) : -1
        view.rippleStrength = elapsed >= 0 && elapsed < 0.65 ? CGFloat(rippleAmplitude) * CGFloat(1 - elapsed / 0.65) : 0
        view.flameStrength = CGFloat(kick)
        if animated {
            // The timer itself targets 60 Hz; marking every timer tick avoids
            // accidentally halving the rate due to floating-point timer jitter.
            let targetFPS = defaults.integer(forKey: "animationFPS")
            if presented && defaults.bool(forKey: "enabled") && (targetFPS >= 60 || now - lastAnimPaint >= 1.0/30.0 - 0.002) {
                lastAnimPaint = now
                view.needsDisplay = true
            }
        } else {
            let effect = view.style == "water" ? Int(view.ripple * 100) : view.style == "fire" ? Int(view.flameStrength * 20) : 0
            let signature: String
            if uiMode == "waveform" {
                signature = "s-\(view.waveStyle)-\(view.bands.map { Int($0 * 24) })-\(view.count)-\(view.brightness)"
            } else {
                signature = "\(Int(ceil(view.level * Float(view.count))))-\(view.showPeak ? Int(view.peak * Float(view.count)) : -1)-\(view.count)-\(view.brightness)-\(view.style)-\(effect)"
            }
            if signature != lastRender { view.needsDisplay = true; lastRender = signature }
        }
        if meter.value > 0.03 { lastSound = now }
        let wantsAwake = defaults.bool(forKey: "awake") && defaults.bool(forKey: "enabled") && now - lastSound < 3
        if wantsAwake && assertion == 0 { IOPMAssertionCreateWithName(kIOPMAssertionTypeNoDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "TouchBeat 播放期间保持显示" as CFString, &assertion) }
        else if !wantsAwake && assertion != 0 { releaseAwake() }
    }
    func menuWillOpen(_ menu: NSMenu) {
        menu.removeAllItems()
        @discardableResult func add(_ title: String, _ action: Selector?, _ state: Bool? = nil, represented: Any? = nil) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: ""); item.target = self; item.representedObject = represented
            if let state = state { item.state = state ? .on : .off }; menu.addItem(item); return item
        }
        if let warning = warning { add("⚠️ \(warning)", nil); menu.addItem(.separator()) }
        add("开启拾音灯", #selector(toggle(_:)), defaults.bool(forKey: "enabled"), represented: "enabled")
        let currentMode = displayMode()
        let styleItem = add("灯带样式（\(StyleCatalog.shortTitle(currentMode))）", nil); let styleMenu = NSMenu(); styleItem.submenu = styleMenu
        for (id, name) in StyleCatalog.modeOrder {
            if id == "ecg" || id == "stereo" { styleMenu.addItem(.separator()) }
            let i = NSMenuItem(title: name, action: #selector(modeSelection(_:)), keyEquivalent: "")
            i.target = self; i.representedObject = id; i.state = currentMode == id ? .on : .off; styleMenu.addItem(i)
        }
        styleMenu.addItem(.separator())
        func paletteSubmenu(_ title: String, _ options: [(String, String)], _ current: String, _ action: Selector) -> NSMenuItem {
            let sub = NSMenu()
            let parent = NSMenuItem(title: title, action: nil, keyEquivalent: ""); parent.submenu = sub; parent.isEnabled = true
            for (name, id) in options {
                let i = NSMenuItem(title: name, action: action, keyEquivalent: "")
                i.target = self; i.representedObject = id; i.state = current == id ? .on : .off; sub.addItem(i)
            }
            return parent
        }
        if currentMode == "waveform" {
            let savedWave = defaults.string(forKey: "waveStyle") ?? "rgb"
            let label = LEDView.wavePalettes.first { $0.1 == savedWave }?.0 ?? "霓虹七彩"
            styleMenu.addItem(paletteSubmenu("波形配色：\(label)", LEDView.wavePalettes, savedWave, #selector(waveStyleSelection(_:))))
        } else if currentMode == "marquee" {
            let savedStyle = defaults.string(forKey: "style") ?? "rainbow"
            styleMenu.addItem(paletteSubmenu("跑马灯配色", [("连续彩虹", "rainbow"), ("水波", "water"), ("火焰", "fire"), ("极光", "aurora"), ("暮色", "sunset"), ("雾蓝", "mistBlue"), ("鼠尾草绿", "sage"), ("灰紫", "lavender"), ("柔琥珀", "amber"), ("灰玫瑰", "rose")], savedStyle, #selector(styleSelection(_:))))
        } else {
            let saved = modePaletteID(currentMode)
            let label = StyleCatalog.paletteName(currentMode, saved)
            styleMenu.addItem(paletteSubmenu("\(StyleCatalog.shortTitle(currentMode))配色：\(label)", StyleCatalog.paletteList(currentMode), saved, #selector(modePaletteSelection(_:))))
        }
        let input = add("音频输入来源", nil); let inputMenu = NSMenu(); input.submenu = inputMenu
        func sourceItem(_ name: String, _ id: String) { let i = NSMenuItem(title: name, action: #selector(source(_:)), keyEquivalent: ""); i.target = self; i.representedObject = id; i.state = defaults.string(forKey: "source") == id ? .on : .off; inputMenu.addItem(i) }
        sourceItem("系统内部音频", "system")
        let devices = inputDevices()
        for d in devices { sourceItem(d.name, d.uid) }
        func choices(_ title: String, _ key: String, _ values: [(String, Double)]) {
            let parent = add(title, nil); let sub = NSMenu(); parent.submenu = sub
            for (label, val) in values { let i = NSMenuItem(title: label, action: #selector(setting(_:)), keyEquivalent: ""); i.target = self; i.representedObject = ["key": key, "value": val] as [String: Any]; i.state = abs(defaults.double(forKey: key) - val) < 0.0001 ? .on : .off; sub.addItem(i) }
        }
        let beatItem = add("节拍检测", nil); let beatMenu = NSMenu(); beatItem.submenu = beatMenu
        for (name, id) in [("动态鼓点（试用）", "dynamic"), ("低频鼓点（原版）", "bass")] {
            let item = NSMenuItem(title: name, action: #selector(beatSelection(_:)), keyEquivalent: "")
            item.target = self; item.representedObject = id; item.state = defaults.string(forKey: "beatMode") == id ? .on : .off; beatMenu.addItem(item)
        }
        choices("拾音灵敏度", "sensitivity", [("低",0.5),("标准",1),("高",1.8),("很高",3)])
        choices("麦克风底噪过滤", "micGate", [("轻",0.003),("标准",0.006),("强",0.012),("很强",0.025)])
        choices("低频增强", "bass", [("关闭",0),("轻",0.5),("标准",1),("强",1.7)])
        if currentMode == "waveform" || currentMode == "marquee" {
            let segmentParent = add(currentMode == "waveform" ? "波形条数：\(max(16, min(64, defaults.integer(forKey: "segments") / 3)))" : "灯格数量：\(defaults.integer(forKey: "segments"))", nil)
            let segmentMenu = NSMenu(); segmentParent.submenu = segmentMenu
            let holder = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 44))
            let slider = NSSlider(value: defaults.double(forKey: "segments"), minValue: 60, maxValue: 180, target: self, action: #selector(segmentSlider(_:)))
            slider.frame = NSRect(x: 14, y: 8, width: 190, height: 26); slider.isContinuous = true
            holder.addSubview(slider)
            let sliderItem = NSMenuItem(); sliderItem.view = holder; segmentMenu.addItem(sliderItem)
            for n in [60, 90, 120, 150, 180] {
                let choice = NSMenuItem(title: "\(n) 格", action: #selector(setting(_:)), keyEquivalent: "")
                choice.target = self; choice.representedObject = ["key": "segments", "value": Double(n)] as [String: Any]
                choice.state = defaults.integer(forKey: "segments") == n ? .on : .off; segmentMenu.addItem(choice)
            }
        }
        choices("动画帧率", "animationFPS", [("60 帧（流畅）",60),("30 帧（省电）",30)])
        choices("亮度", "brightness", [("25%",0.25),("50%",0.5),("75%",0.75),("100%",1)])
        choices("回落速度", "release", [("快 · 120 ms",0.12),("标准 · 190 ms",0.19),("慢 · 250 ms",0.25)])
        add("峰值保持", #selector(toggle(_:)), defaults.bool(forKey: "peak"), represented: "peak")
        add("全局常驻", #selector(toggle(_:)), defaults.bool(forKey: "global"), represented: "global")
        add("全宽模式（覆盖控制区）", #selector(toggle(_:)), defaults.bool(forKey: "fullWidth"), represented: "fullWidth")
        add("播放期间保持屏幕常亮", #selector(toggle(_:)), defaults.bool(forKey: "awake"), represented: "awake")
        add("开机自启动", #selector(login(_:)), SMAppService.mainApp.status == .enabled)
        add("常驻栏显示开关按钮", #selector(toggle(_:)), defaults.bool(forKey: "trayButton"), represented: "trayButton")
        menu.addItem(.separator())
        add("恢复原生 Touch Bar", #selector(restore), nil)
        add("退出 TouchBeat", #selector(quit), nil)
    }
    @objc func setting(_ sender: NSMenuItem) { guard let obj = sender.representedObject as? [String: Any], let key = obj["key"] as? String, let value = obj["value"] as? Double else { return }; defaults.set(value, forKey: key) }
    @objc func beatSelection(_ sender: NSMenuItem) { if let id = sender.representedObject as? String { defaults.set(id, forKey: "beatMode") } }
    @objc func styleSelection(_ sender: NSMenuItem) { if let id = sender.representedObject as? String { defaults.set(id, forKey: "style"); defaults.set("marquee", forKey: "displayMode") } }
    @objc func waveStyleSelection(_ sender: NSMenuItem) { if let id = sender.representedObject as? String { defaults.set(id, forKey: "waveStyle"); defaults.set("waveform", forKey: "displayMode") } }
    @objc func modePaletteSelection(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        let mode = displayMode()
        var saved = defaults.dictionary(forKey: "modePalette") as? [String: String] ?? [:]
        saved[mode] = id
        defaults.set(saved, forKey: "modePalette")
        defaults.set(mode, forKey: "displayMode")
    }
    @objc func modeSelection(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        defaults.set(id, forKey: "displayMode")
        if id == "marquee" && (defaults.string(forKey: "style") ?? "rainbow") == "spectrum" { defaults.set("rainbow", forKey: "style") }
    }
    @objc func segmentSlider(_ sender: NSSlider) { defaults.set(Int(sender.doubleValue.rounded()), forKey: "segments") }
    @objc func source(_ sender: NSMenuItem) { guard let id = sender.representedObject as? String else { return }; defaults.set(id, forKey: "source"); if defaults.bool(forKey: "enabled") { start() } }
    @objc func toggle(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        defaults.set(!defaults.bool(forKey: key), forKey: key)
        if key == "enabled" { if defaults.bool(forKey: key) { start() } else { stop() } }
        if key == "global" { if defaults.bool(forKey: key) && defaults.bool(forKey: "enabled") { present() } else { dismiss() } }
        if key == "fullWidth" && defaults.bool(forKey: "global") && defaults.bool(forKey: "enabled") {
            dismiss(); view.useWidth(621); present()
        }
        if key == "trayButton" { if defaults.bool(forKey: key) { attachTrayItem() } else { detachTrayItem() } }
    }
    @objc func login(_ sender: NSMenuItem) {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
        catch { warning = "自启动设置失败：\(error.localizedDescription)" }
    }
    @objc func restore() { defaults.set(false, forKey: "enabled"); stop() }
    @objc func quit() { stop(); detachTrayItem(); NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) { timer?.invalidate(); stop(); detachTrayItem(); setSystemModalCloseBoxVisible(true) }
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
