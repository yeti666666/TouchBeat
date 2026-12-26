import AppKit
import Foundation

/// Audio-derived state for the six additional Touch Bar presentations.
final class ExtendedStyleFX {
    static let modes: Set<String> = ["stereo", "scope", "terrain", "trace", "prism", "grain"]
    private(set) var mode = ""
    private(set) var bands = [CGFloat](repeating: 0, count: 32)
    private(set) var level: CGFloat = 0
    private(set) var kick: CGFloat = 0
    private(set) var left: CGFloat = 0
    private(set) var right: CGFloat = 0
    private(set) var scopeMin: [Float] = []
    private(set) var scopeMax: [Float] = []
    private(set) var scopeHighFirst: [Bool] = []
    private(set) var scopeGain: CGFloat = 1
    private(set) var time: Double = 0
    private let historyLength = 96
    private var history = [[CGFloat]](repeating: [CGFloat](repeating: 0, count: 96), count: 3)
    private var historyIndex = 0
    private var historyAccumulator: Double = 0

    private func clamp(_ n: CGFloat) -> CGFloat { min(1, max(0, n)) }
    func activate(_ next: String) {
        guard next != mode else { return }
        mode = next
        bands = [CGFloat](repeating: 0, count: 32)
        level = 0; kick = 0; left = 0; right = 0
        scopeMin = []; scopeMax = []; scopeHighFirst = []
        history = [[CGFloat]](repeating: [CGFloat](repeating: 0, count: historyLength), count: 3)
        historyIndex = 0; historyAccumulator = 0
    }
    func bandAt(_ x: CGFloat) -> CGFloat {
        guard !bands.isEmpty else { return 0 }
        let p = clamp(x) * CGFloat(bands.count - 1)
        let a = Int(p), b = min(bands.count - 1, a + 1), f = p - CGFloat(a)
        return bands[a] * (1 - f) + bands[b] * f
    }
    func historyAt(row: Int, column: Int) -> CGFloat {
        guard row >= 0 && row < 3 && column >= 0 && column < historyLength else { return 0 }
        return history[row][(historyIndex + column) % historyLength]
    }
    var historyCount: Int { historyLength }

    func update(dt rawDt: Double, metrics: Metrics, fresh: Bool, level rawLevel: Float, kick rawKick: Float) {
        let dt = CGFloat(min(0.05, max(0.001, rawDt)))
        time += Double(dt)
        let targetLevel = fresh ? clamp(CGFloat(rawLevel)) : 0
        level += (targetLevel - level) * (1 - exp(-dt / (targetLevel > level ? 0.025 : 0.14)))
        kick = fresh ? clamp(CGFloat(rawKick)) : 0
        for i in bands.indices {
            let target = fresh && i < metrics.bands.count ? clamp(CGFloat(metrics.bands[i])) : 0
            let tau: CGFloat = target > bands[i] ? 0.035 : 0.14
            bands[i] += (target - bands[i]) * (1 - exp(-dt / tau))
        }
        let l = fresh ? max(0, CGFloat(metrics.leftRMS)) : 0
        let r = fresh ? max(0, CGFloat(metrics.rightRMS)) : 0
        let reference = max(l, r)
        let stereoSignal = max(0, reference - 0.0012)
        let stereoBase = stereoSignal > 0 ? max(level, min(0.85, pow(stereoSignal * 4, 0.58) * 0.55)) : 0
        let tl = reference > 0.0012 ? clamp(stereoBase * l / reference) : 0
        let tr = reference > 0.0012 ? clamp(stereoBase * r / reference) : 0
        left += (tl - left) * (1 - exp(-dt / (tl > left ? 0.025 : 0.15)))
        right += (tr - right) * (1 - exp(-dt / (tr > right ? 0.025 : 0.15)))
        scopeMin = fresh ? metrics.scopeMin : []
        scopeMax = fresh ? metrics.scopeMax : []
        scopeHighFirst = fresh ? metrics.scopeHighFirst : []
        scopeGain = 1 / max(0.025, max(l, r) * 1.7)
        if mode == "trace" {
            historyAccumulator += Double(dt)
            let low = bands[0..<10].reduce(0, +) / 10
            let mid = bands[10..<22].reduce(0, +) / 12
            let high = bands[22..<32].reduce(0, +) / 10
            while historyAccumulator >= 0.04 {
                historyAccumulator -= 0.04
                history[0][historyIndex] = max(low, kick * 0.75)
                history[1][historyIndex] = mid
                history[2][historyIndex] = high
                historyIndex = (historyIndex + 1) % historyLength
            }
        }
    }
}

enum ExtendedStyleRenderer {
    private static func clamp(_ n: CGFloat) -> CGFloat { min(1, max(0, n)) }
    static func draw(mode: String, palette: String, fx: ExtendedStyleFX, in rect: CGRect, brightness: CGFloat) {
        guard rect.width > 10, rect.height > 1 else { return }
        let c = StyleCatalog.paletteColors(mode, palette)
        switch mode {
        case "stereo": stereo(c, fx, rect, brightness, rainbow: palette == "stereoRGB")
        case "scope": scope(c, fx, rect, brightness, rainbow: palette == "scopeRGB")
        case "terrain": terrain(c, fx, rect, brightness, rainbow: palette == "terrainRGB")
        case "trace": trace(c, fx, rect, brightness, rainbow: palette == "traceRGB")
        case "prism": prism(c, fx, rect, brightness, rainbow: palette == "prismRGB")
        case "grain": grain(c, fx, rect, brightness, rainbow: palette == "grainRGB")
        default: break
        }
    }
    // 流动色相：整套彩虹每秒推进 0.16 圈，颜色随时间平移而不是钉在固定位置。
    private static let flowSpeed: CGFloat = 0.16
    static func rgbFlowColor(_ hue: CGFloat, _ saturation: CGFloat = 0.86, _ value: CGFloat = 1) -> TBColor {
        let h = (hue - floor(hue)) * 6
        let s = min(1, max(0, saturation)), v = min(1, max(0, value))
        let c = v * s, x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)), m = v - c
        let (r, g, b): (CGFloat, CGFloat, CGFloat)
        switch Int(h) {
        case 0: (r, g, b) = (c, x, 0)
        case 1: (r, g, b) = (x, c, 0)
        case 2: (r, g, b) = (0, c, x)
        case 3: (r, g, b) = (0, x, c)
        case 4: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        return TBColor(r: r + m, g: g + m, b: b + m)
    }
    // 红 → 橙 → 黄 → 绿 → 青 → 蓝 → 紫，位置按距中心的绝对距离，从两侧各自向外的同一顺序展开。
    // 暖色（红橙黄绿）压在最靠中心约 10% 的距离里快速走完；冷色里青到蓝占一段，蓝到紫几乎一掠而过：
    // 青约 18%、蓝约 30%、紫约 38% 到达，之后一直保持纯紫到边缘，不拖蓝紫灰的过渡带。
    static let rainbowStops: [(CGFloat, TBColor)] = [
        (0.00, TBColor(0xFF3A32)), (0.07, TBColor(0xFF8A1F)), (0.14, TBColor(0xFFE22E)),
        (0.25, TBColor(0x36E05A)), (0.38, TBColor(0x18E0E8)), (0.53, TBColor(0x2F6BFF)),
        (0.66, TBColor(0x9B4DFF)), (1.00, TBColor(0x9B4DFF))
    ]
    static func stereoRainbowColor(_ distance: CGFloat) -> TBColor {
        let d = clamp(distance)
        for i in 0..<(rainbowStops.count - 1) {
            let (p0, c0) = rainbowStops[i], (p1, c1) = rainbowStops[i + 1]
            if d <= p1 { return c0.mix(c1, (d - p0) / (p1 - p0)) }
        }
        return rainbowStops.last!.1
    }
    // Each half uses the measured RMS of its own channel. Mono inputs mirror the same channel.
    private static func stereo(_ c: [TBColor], _ fx: ExtendedStyleFX, _ r: CGRect, _ brightness: CGFloat, rainbow: Bool) {
        guard rainbow || c.count >= 2 else { return }
        let count = 72, gap: CGFloat = 0.65, centerGap: CGFloat = 5
        let half = (r.width - centerGap) / 2, pitch = half / CGFloat(count)
        for (side, value) in [(0, fx.left), (1, fx.right)] {
            let lit = min(count, max(0, Int(ceil(value * CGFloat(count)))))
            guard lit > 0 else { continue }
            func xFor(_ i: Int) -> CGFloat {
                side == 0 ? r.midX - centerGap/2 - CGFloat(i + 1) * pitch : r.midX + centerGap/2 + CGFloat(i) * pitch
            }
            func heightFor(_ distance: CGFloat) -> CGFloat {
                r.height * (0.50 + 0.18 * value + 0.09 * (1 - distance) * fx.kick)
            }
            if rainbow {
                let alpha = (0.65 + value * 0.28) * brightness
                for i in 0..<lit {
                    let distance = CGFloat(i) / CGFloat(count - 1)
                    let cell = NSRect(x: xFor(i) + gap/2, y: r.midY - heightFor(distance)/2, width: max(0.5, pitch - gap), height: heightFor(distance))
                    stereoRainbowColor(distance).ns(alpha, brightness).setFill()
                    NSBezierPath(roundedRect: cell, xRadius: 0.9, yRadius: 0.9).fill()
                }
                // 只有中心那一根时保持纯红，不加高光冲淡红色。
                if lit >= 2 {
                    let i = lit - 1
                    stereoRainbowColor(CGFloat(i) / CGFloat(count - 1)).mix(TBColor(0xFFFFFF), 0.55)
                        .ns((0.45 + 0.5 * value) * brightness, brightness).setFill()
                    NSBezierPath(roundedRect: NSRect(x: xFor(i) + gap/2, y: r.midY - r.height * 0.33, width: max(0.5, pitch - gap), height: r.height * 0.66), xRadius: 1, yRadius: 1).fill()
                }
                continue
            }
            let paths = (0..<6).map { _ in NSBezierPath() }
            for i in 0..<lit {
                let distance = CGFloat(i) / CGFloat(count-1)
                let height = heightFor(distance)
                let cell = NSRect(x: xFor(i) + gap/2, y: r.midY - height/2, width: max(0.5, pitch - gap), height: height)
                paths[min(5, i*6/count)].appendRoundedRect(cell,xRadius:0.9,yRadius:0.9)
            }
            for b in paths.indices {
                let color = c[side].mix(TBColor(0xFFFFFF), CGFloat(5-b) * 0.045)
                color.ns((0.65 + value*0.28) * brightness, brightness).setFill(); paths[b].fill()
            }
            let i = lit-1, tipX = xFor(i)
            c[side].mix(TBColor(0xFFFFFF),0.58).ns((0.45+0.5*value)*brightness,brightness).setFill()
            NSBezierPath(roundedRect:NSRect(x:tipX+gap/2,y:r.midY-r.height*0.33,width:max(0.5,pitch-gap),height:r.height*0.66),xRadius:1,yRadius:1).fill()
        }
    }
    // Min/max envelope of actual captured samples, ~256 ms at 500 Hz buckets.
    private static func scope(_ c: [TBColor], _ fx: ExtendedStyleFX, _ r: CGRect, _ brightness: CGFloat, rainbow: Bool) {
        guard c.count >= 2, fx.scopeMin.count > 1, fx.scopeMin.count == fx.scopeMax.count,
              fx.scopeMin.count == fx.scopeHighFirst.count else { return }
        let flow = CGFloat(fx.time) * flowSpeed
        let n = fx.scopeMin.count
        let magnitude = zip(fx.scopeMin, fx.scopeMax).reduce(Float(0)) { max($0, max(abs($1.0), abs($1.1))) }
        guard magnitude > 0.0012 else { return }
        let mid = r.midY, amplitude = r.height * 0.43
        let fill = NSBezierPath()
        for i in 0..<n {
            let x = r.minX + r.width * CGFloat(i)/CGFloat(n-1)
            let y = mid + max(-1,min(1,CGFloat(fx.scopeMax[i])*fx.scopeGain))*amplitude
            if i == 0 { fill.move(to:NSPoint(x:x,y:y)) } else { fill.line(to:NSPoint(x:x,y:y)) }
        }
        for i in (0..<n).reversed() {
            let x = r.minX + r.width * CGFloat(i)/CGFloat(n-1)
            let y = mid + max(-1,min(1,CGFloat(fx.scopeMin[i])*fx.scopeGain))*amplitude
            fill.line(to:NSPoint(x:x,y:y))
        }
        fill.close(); (rainbow ? rgbFlowColor(flow + 0.08, 0.85) : c[0]).ns(0.10*brightness,brightness).setFill(); fill.fill()
        let paths = (0..<4).map { _ in NSBezierPath() }
        var previous: NSPoint?
        for i in 0..<n {
            let values: (Float, Float) = fx.scopeHighFirst[i] ? (fx.scopeMax[i], fx.scopeMin[i]) : (fx.scopeMin[i], fx.scopeMax[i])
            let x0 = r.minX+r.width*(CGFloat(i)+0.20)/CGFloat(n), x1 = r.minX+r.width*(CGFloat(i)+0.80)/CGFloat(n)
            let p0 = NSPoint(x:x0,y:mid+max(-1,min(1,CGFloat(values.0)*fx.scopeGain))*amplitude)
            let p1 = NSPoint(x:x1,y:mid+max(-1,min(1,CGFloat(values.1)*fx.scopeGain))*amplitude)
            let path = paths[min(3,i*4/n)]
            if i == 0 || i % max(1,n/4) == 0 { path.move(to:previous ?? p0) }
            path.line(to:p0); path.line(to:p1); previous = p1
        }
        for i in paths.indices {
            let line=paths[i];line.lineJoinStyle = .round;line.lineCapStyle = .round;line.lineWidth = 1.0
            let t = CGFloat(i) / CGFloat(max(1, paths.count-1))
            let color = rainbow ? rgbFlowColor(flow + t * 0.62)
                : (c.count >= 3 && t > 0.5 ? c[1].mix(c[2],(t-0.5)*2) : c[0].mix(c[1],t*2))
            color.ns(0.90*brightness,brightness).setStroke();line.stroke()
        }
    }
    private static func terrain(_ c: [TBColor], _ fx: ExtendedStyleFX, _ r: CGRect, _ brightness: CGFloat, rainbow: Bool) {
        guard c.count >= 3, max(fx.level, fx.bands.max() ?? 0) > 0.01 else { return }
        let flow = CGFloat(fx.time) * flowSpeed
        let n = 96, base = r.minY + r.height * 0.08
        func mountain(_ multiplier: CGFloat, _ offset: CGFloat) -> NSBezierPath {
            let p=NSBezierPath();p.move(to:NSPoint(x:r.minX,y:base))
            for i in 0..<n {
                let x=CGFloat(i)/CGFloat(n-1), energy=fx.bandAt(x)
                p.line(to:NSPoint(x:r.minX+x*r.width,y:base+r.height*(offset+multiplier*pow(energy,0.70))))
            }
            p.line(to:NSPoint(x:r.maxX,y:base));p.close();return p
        }
        let background = mountain(0.34,0.08)
        (rainbow ? rgbFlowColor(flow + 0.55, 0.70) : c[0].mix(c[1],0.45)).ns(0.30*brightness,brightness).setFill();background.fill()
        let fill = mountain(0.76,0)
        if rainbow {
            NSGradient(starting: rgbFlowColor(flow, 0.88).ns(0.62*brightness,brightness), ending: rgbFlowColor(flow + 0.24, 0.88).ns(0.68*brightness,brightness))?.draw(in:fill,angle:0)
        } else {
            NSGradient(starting:c[0].ns(0.62*brightness,brightness),ending:c[1].ns(0.68*brightness,brightness))?.draw(in:fill,angle:0)
        }
        let ridge=NSBezierPath(), highlights=NSBezierPath()
        for i in 0..<n {
            let x=CGFloat(i)/CGFloat(n-1), energy=fx.bandAt(x)
            let pt=NSPoint(x:r.minX+x*r.width,y:base+r.height*0.76*pow(energy,0.70))
            if i == 0 { ridge.move(to:pt) } else { ridge.line(to:pt) }
            if i > 1 && i < n-2 && i % 3 == 0 && energy > 0.32 && energy >= fx.bandAt(CGFloat(i-2)/CGFloat(n-1)) && energy >= fx.bandAt(CGFloat(i+2)/CGFloat(n-1)) {
                highlights.appendOval(in:NSRect(x:pt.x-1.1,y:pt.y-1.1,width:2.2,height:2.2))
            }
        }
        let ridgeColor = rainbow ? rgbFlowColor(flow + 0.5, 0.5) : c[2]
        ridge.lineWidth = 1.1; ridge.lineJoinStyle = .round; ridgeColor.ns(0.86*brightness,brightness).setStroke(); ridge.stroke()
        ridgeColor.ns(0.75*brightness,brightness).setFill();highlights.fill()
    }
    private static func trace(_ c: [TBColor], _ fx: ExtendedStyleFX, _ r: CGRect, _ brightness: CGFloat, rainbow: Bool) {
        guard c.count >= 3 else { return }
        let cols = fx.historyCount, slot = r.width / CGFloat(cols), rowH = r.height / 3
        if rainbow {
            let flow = CGFloat(fx.time) * flowSpeed
            for row in 0..<3 {
                for col in 0..<cols {
                    let e = fx.historyAt(row:row,column:col)
                    let age = 0.28 + 0.72 * CGFloat(col) / CGFloat(max(1, cols-1))
                    let shade = min(8, max(0, Int(pow(e, 0.72) * age * 8 + 0.5)))
                    guard shade > 0 else { continue }
                    let cell = NSRect(x:r.minX+CGFloat(col)*slot+0.35,y:r.maxY-CGFloat(row+1)*rowH+0.7,width:max(0.5,slot-0.7),height:max(0.5,rowH-1.4))
                    let hue = flow - CGFloat(col) / CGFloat(max(1, cols-1)) * 0.62 + CGFloat(row) * 0.10
                    rgbFlowColor(hue, 0.88).ns(CGFloat(shade)/8 * 0.92 * brightness, brightness).setFill()
                    NSBezierPath(roundedRect:cell,xRadius:0.7,yRadius:0.7).fill()
                }
            }
            return
        }
        // Batch by row and intensity to keep redraw work small.
        for row in 0..<3 {
            for shade in 1...8 {
                let path = NSBezierPath()
                for col in 0..<cols {
                    let e = fx.historyAt(row:row,column:col)
                    let age = 0.28 + 0.72 * CGFloat(col) / CGFloat(max(1, cols-1))
                    let quantized = min(8, max(0, Int(pow(e, 0.72) * age * 8 + 0.5)))
                    if quantized != shade { continue }
                    let cell = NSRect(x:r.minX+CGFloat(col)*slot+0.35,y:r.maxY-CGFloat(row+1)*rowH+0.7,width:max(0.5,slot-0.7),height:max(0.5,rowH-1.4))
                    path.appendRoundedRect(cell,xRadius:0.7,yRadius:0.7)
                }
                c[row].ns(CGFloat(shade)/8 * 0.92 * brightness,brightness).setFill(); path.fill()
            }
        }
    }
    private static func prism(_ c: [TBColor], _ fx: ExtendedStyleFX, _ r: CGRect, _ brightness: CGFloat, rainbow: Bool) {
        guard c.count >= 3, max(fx.level, fx.bands.max() ?? 0) > 0.01 else { return }
        let widths: [CGFloat] = [1.3,0.7,1.1,0.8,1.25,0.65,1.1,0.9,1.3,0.7,1.15,0.85]
        let total = widths.reduce(0,+), unit = r.width/total
        let flow = CGFloat(fx.time) * flowSpeed
        var x = r.minX
        for i in widths.indices {
            let width = widths[i]*unit, e = clamp(fx.bandAt((CGFloat(i)+0.5)/CGFloat(widths.count))*0.78+fx.level*0.18+fx.kick*(i<4 ? 0.15:0))
            if e > 0.015 {
                let inset: CGFloat=1.0, skew=min(4,width*0.15)
                let p=NSBezierPath();p.move(to:NSPoint(x:x+inset+skew,y:r.minY+1));p.line(to:NSPoint(x:x+width-inset,y:r.minY+1));p.line(to:NSPoint(x:x+width-inset-skew,y:r.maxY-1));p.line(to:NSPoint(x:x+inset,y:r.maxY-1));p.close()
                let t=CGFloat(i)/CGFloat(widths.count-1)
                let color: TBColor
                let shade = (0.20+e*0.62)*brightness
                if rainbow {
                    // 每个色块内部一段相位随时间平移的彩虹渐变，渐变方向轻微摆动，颜色像在玻璃里流动。
                    let hue = flow + CGFloat(i) * 0.085
                    let angle = CGFloat(sin(fx.time * 1.3 + Double(i) * 0.8)) * 32
                    NSGradient(starting: rgbFlowColor(hue, 0.86).ns(shade, brightness),
                               ending: rgbFlowColor(hue + 0.26, 0.86).ns(shade, brightness))?.draw(in: p, angle: angle)
                    color = rgbFlowColor(hue + 0.13, 0.86)
                } else {
                    color = t < 0.5 ? c[0].mix(c[1],t*2) : c[1].mix(c[2],(t-0.5)*2)
                    color.ns(shade,brightness).setFill();p.fill()
                }
                let facet=NSBezierPath();facet.move(to:NSPoint(x:x+inset,y:r.maxY-1));facet.line(to:NSPoint(x:x+width-inset-skew,y:r.maxY-1));facet.line(to:NSPoint(x:x+width*0.38,y:r.midY));facet.close()
                color.mix(TBColor(0xFFFFFF),0.48).ns(e*0.22*brightness,brightness).setFill();facet.fill()
                color.mix(TBColor(0xFFFFFF),0.38).ns(e*0.75*brightness,brightness).setStroke();p.lineWidth=0.7;p.stroke()
            }
            x += width
        }
    }
    private static func grain(_ c: [TBColor], _ fx: ExtendedStyleFX, _ r: CGRect, _ brightness: CGFloat, rainbow: Bool) {
        guard c.count >= 3, max(fx.level, fx.bands.max() ?? 0) > 0.01 else { return }
        let columns=108, rows=6, w=r.width/CGFloat(columns), h=r.height/CGFloat(rows)
        if rainbow {
            let flow = CGFloat(fx.time) * flowSpeed
            for column in 0..<columns {
                let x=CGFloat(column)/CGFloat(columns-1)
                let energy=clamp(fx.level*0.48+fx.bandAt(x)*0.52+fx.kick*(x<0.25 ? 0.15:0))
                let path=NSBezierPath()
                for row in 0..<rows {
                    let threshold=CGFloat((column*53+row*29+17)%109)/109
                    if energy <= threshold { continue }
                    let dotWidth=max(0.7,w*(0.45+0.40*energy)),dotHeight=max(0.7,h*(0.42+0.34*energy))
                    let cell=NSRect(x:r.minX+CGFloat(column)*w+(w-dotWidth)/2,y:r.minY+CGFloat(row)*h+(h-dotHeight)/2,width:dotWidth,height:dotHeight)
                    path.appendRoundedRect(cell,xRadius:0.55,yRadius:0.55)
                }
                let hue = flow + CGFloat(column) / CGFloat(columns - 1) * 0.78
                rgbFlowColor(hue, 0.86).mix(TBColor(0xFFFFFF),0.10*fx.kick)
                    .ns((0.70+fx.level*0.20)*brightness,brightness).setFill();path.fill()
            }
            return
        }
        for colorIndex in 0..<3 {
            let path=NSBezierPath()
            for row in 0..<rows { for column in 0..<columns where min(2,column*3/columns)==colorIndex {
                let x=CGFloat(column)/CGFloat(columns-1)
                let energy=clamp(fx.level*0.48+fx.bandAt(x)*0.52+fx.kick*(x<0.25 ? 0.15:0))
                // Fixed spatial ordering: density, size and brightness come from live audio.
                let threshold=CGFloat((column*53+row*29+17)%109)/109
                if energy <= threshold { continue }
                let dotWidth=max(0.7,w*(0.45+0.40*energy)),dotHeight=max(0.7,h*(0.42+0.34*energy))
                let cell=NSRect(x:r.minX+CGFloat(column)*w+(w-dotWidth)/2,y:r.minY+CGFloat(row)*h+(h-dotHeight)/2,width:dotWidth,height:dotHeight)
                path.appendRoundedRect(cell,xRadius:0.55,yRadius:0.55)
            } }
            c[colorIndex].mix(TBColor(0xFFFFFF),0.10*fx.kick).ns((0.70+fx.level*0.20)*brightness,brightness).setFill();path.fill()
        }
    }
}
