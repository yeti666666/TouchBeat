import AppKit
let names = ["stereo", "scope", "terrain", "trace", "prism", "grain"]
precondition(names.allSatisfy { StyleCatalog.isNew($0) && StyleCatalog.paletteList($0).count >= 3 })
precondition(StyleCatalog.paletteList("stereo").map { $0.1 } == ["stereoTide", "stereoDusk", "stereoSilver", "stereoRGB"])
precondition(Set(names.flatMap { StyleCatalog.paletteList($0).map { $0.1 } }).count == 19)
func hue(_ c: TBColor) -> CGFloat {
    let mx = max(c.r, c.g, c.b), mn = min(c.r, c.g, c.b), d = mx - mn
    guard d > 0.0001 else { return 0 }
    var h: CGFloat
    if mx == c.r { h = (c.g - c.b) / d } else if mx == c.g { h = 2 + (c.b - c.r) / d } else { h = 4 + (c.r - c.g) / d }
    h /= 6
    return h < 0 ? h + 1 : h
}
let rainbowStart = ExtendedStyleRenderer.stereoRainbowColor(0)
precondition(rainbowStart.r > 0.95 && rainbowStart.g < 0.3 && rainbowStart.b < 0.35, "Center of stereo rainbow must be red")
var lastHue: CGFloat = -1
for step in 0...72 {
    let h = hue(ExtendedStyleRenderer.stereoRainbowColor(CGFloat(step) / 72))
    precondition(h >= lastHue - 0.004, "Stereo rainbow hue must run red→purple outward without reversing")
    lastHue = h
}
precondition(lastHue > 0.7 && lastHue < 0.85, "Outer edge of stereo rainbow must be blue-purple")
let greenHue = hue(ExtendedStyleRenderer.stereoRainbowColor(0.25))
let coolHue = hue(ExtendedStyleRenderer.stereoRainbowColor(0.53))
let midHue = hue(ExtendedStyleRenderer.stereoRainbowColor(0.66))
precondition(greenHue > 0.32 && greenHue < 0.42, "Green zone should sit at 25% of the half")
precondition(hue(ExtendedStyleRenderer.stereoRainbowColor(0.45)) < 0.60, "Blue and purple must not start before 53% of the half")
precondition(coolHue > 0.60 && coolHue < 0.64, "Blue should show by 53% of the half")
precondition(midHue > 0.70 && midHue < 0.78, "66% distance should be pure purple")
precondition(hue(ExtendedStyleRenderer.stereoRainbowColor(0.64)) > 0.70, "Purple must be reached by 64% of the half")
precondition(hue(ExtendedStyleRenderer.stereoRainbowColor(0.80)) > 0.72, "Outer region must stay purple")
let fx = ExtendedStyleFX()
var m = Metrics(); m.level = 0.1; m.leftRMS = 0.20; m.rightRMS = 0.05; m.stereoAvailable = true; m.bands = [Float](repeating: 0.65, count: 32); m.scopeMin = [Float](repeating:-0.1,count:128); m.scopeMax = [Float](repeating:0.1,count:128); m.scopeHighFirst = [Bool](repeating:false,count:128)
fx.activate("stereo")
for _ in 0..<60 { fx.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.4) }
precondition(fx.left > fx.right * 2, "Stereo channel independence was lost")
fx.activate("trace")
for _ in 0..<60 { fx.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.4) }
precondition((0..<fx.historyCount).contains { fx.historyAt(row:0,column:$0) > 0.1 }, "Trace did not record incoming data")
for _ in 0..<360 { fx.update(dt:1.0/60,metrics:m,fresh:false,level:0,kick:0) }
precondition((0..<fx.historyCount).allSatisfy { fx.historyAt(row:0,column:$0) < 0.001 }, "Old history must fade out after silence")
fx.activate("scope"); fx.update(dt:0.02,metrics:m,fresh:true,level:0.5,kick:0.4)
precondition(fx.scopeMin.count == 128 && fx.scopeMax.count == 128)
fx.update(dt:0.02,metrics:m,fresh:false,level:0,kick:0)
precondition(fx.scopeMin.isEmpty && fx.scopeMax.isEmpty, "Scope must drop stale input")
print("Six modes, palettes, stereo independence and history decay passed")
