import AppKit
import Foundation

struct TBColor {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    init(_ hex: UInt32) {
        r = CGFloat((hex >> 16) & 0xFF) / 255
        g = CGFloat((hex >> 8) & 0xFF) / 255
        b = CGFloat(hex & 0xFF) / 255
    }
    init(r: CGFloat, g: CGFloat, b: CGFloat) { self.r = r; self.g = g; self.b = b }
    func mix(_ other: TBColor, _ t: CGFloat) -> TBColor {
        let k = min(1, max(0, t))
        return TBColor(r: r + (other.r - r) * k, g: g + (other.g - g) * k, b: b + (other.b - b) * k)
    }
    func ns(_ alpha: CGFloat = 1, _ brightness: CGFloat = 1) -> NSColor {
        let k = max(0, brightness)
        return NSColor(calibratedRed: min(1, r * k), green: min(1, g * k), blue: min(1, b * k), alpha: max(0, min(1, alpha)))
    }
}

enum StyleCatalog {
    static let modeOrder: [(String, String)] = [
        ("waveform", "全波形模式（左低右高）"),
        ("marquee", "跑马灯模式"),
        ("ecg", "心电脉冲"),
        ("aurora", "极光丝带"),
        ("vu", "点阵电平"),
        ("steps", "节拍格子"),
        ("dust", "星尘粒子"),
        ("ripple", "心跳涟漪"),
        ("stereo", "立体声对冲"),
        ("scope", "声纹示波器"),
        ("terrain", "频率地形"),
        ("trace", "节奏留痕"),
        ("prism", "棱镜切片"),
        ("grain", "颗粒声墙")
    ]
    static let newModes = ["ecg", "aurora", "vu", "steps", "dust", "ripple", "stereo", "scope", "terrain", "trace", "prism", "grain"]
    static let shortTitles: [String: String] = [
        "waveform": "全波形", "marquee": "跑马灯",
        "ecg": "心电脉冲", "aurora": "极光丝带", "vu": "点阵电平",
        "steps": "节拍格子", "dust": "星尘粒子", "ripple": "心跳涟漪",
        "stereo": "立体声对冲", "scope": "声纹示波器", "terrain": "频率地形",
        "trace": "节奏留痕", "prism": "棱镜切片", "grain": "颗粒声墙"
    ]
    static func isNew(_ mode: String) -> Bool { newModes.contains(mode) }
    static func shortTitle(_ mode: String) -> String { shortTitles[mode] ?? "全波形" }

    static let palettes: [String: [(String, String)]] = [
        "ecg": [("监护绿", "ecgGreen"), ("除颤红", "ecgRed"), ("冰蓝", "ecgIce")],
        "aurora": [("极光青紫", "auroraClassic"), ("翡翠极光", "auroraEmerald"), ("熔岩极光", "auroraLava")],
        "vu": [("复古荧光", "vuRetro"), ("冰点蓝", "vuIce"), ("霓虹紫", "vuNeon")],
        "steps": [("霓虹节拍", "stepsNeon"), ("电光青柠", "stepsLime"), ("落日节拍", "stepsSunset")],
        "dust": [("翡翠星尘", "dustEmerald"), ("落日星尘", "dustSunset"), ("樱花星尘", "dustSakura")],
        "ripple": [("脉搏潮红", "ripplePulse"), ("玫瑰金", "rippleRose"), ("冰川蓝", "rippleIce")],
        "stereo": [("海盐青橙", "stereoTide"), ("暮紫樱粉", "stereoDusk"), ("雾银极简", "stereoSilver"), ("RGB 彩虹", "stereoRGB")],
        "scope": [("荧光青", "scopeMint"), ("琥珀金", "scopeAmber"), ("冰霜蓝", "scopeIce"), ("RGB 流光", "scopeRGB")],
        "terrain": [("夜山紫", "terrainNight"), ("深海蓝", "terrainDeep"), ("暖金沙丘", "terrainSand"), ("RGB 流光", "terrainRGB")],
        "trace": [("冷暖三色", "traceTrio"), ("极光三色", "traceAurora"), ("霓虹三色", "traceNeon"), ("RGB 流光", "traceRGB")],
        "prism": [("烟紫玻璃", "prismSmoke"), ("冰川青", "prismIce"), ("香槟金", "prismGold"), ("RGB 流光", "prismRGB")],
        "grain": [("微光青紫", "grainViolet"), ("熔金橙红", "grainGold"), ("低饱和灰蓝", "grainSlate"), ("RGB 流光", "grainRGB")]
    ]
    static let defaultPalette: [String: String] = [
        "ecg": "ecgGreen", "aurora": "auroraClassic", "vu": "vuRetro",
        "steps": "stepsNeon", "dust": "dustEmerald", "ripple": "ripplePulse",
        "stereo": "stereoTide", "scope": "scopeMint", "terrain": "terrainNight",
        "trace": "traceTrio", "prism": "prismSmoke", "grain": "grainViolet"
    ]
    static func paletteList(_ mode: String) -> [(String, String)] { palettes[mode] ?? [] }
    static func paletteName(_ mode: String, _ id: String) -> String {
        paletteList(mode).first { $0.1 == id }?.0 ?? paletteList(mode).first?.0 ?? ""
    }
    static let colors: [String: [TBColor]] = [
        "ecgGreen": [TBColor(0x3BE477), TBColor(0xEAFFF2)],
        "ecgRed": [TBColor(0xFF4D5E), TBColor(0xFFE9D6)],
        "ecgIce": [TBColor(0x4FC3FF), TBColor(0xF0FAFF)],

        "auroraClassic": [TBColor(0x9B7BFF), TBColor(0xFF6FD8), TBColor(0x4FA8FF), TBColor(0x2FF5C8)],
        "auroraEmerald": [TBColor(0x2A8CFF), TBColor(0x22E0C0), TBColor(0x4CFF8A), TBColor(0xD8FF6B)],
        "auroraLava": [TBColor(0xFF3D7A), TBColor(0xFF6A4D), TBColor(0xFFA53D), TBColor(0xFFE27A)],

        "vuRetro": [TBColor(0x33E08A), TBColor(0xB9F04A), TBColor(0xFFD447)],
        "vuIce": [TBColor(0x3F9BFF), TBColor(0x6FE6FF), TBColor(0xF2FBFF)],
        "vuNeon": [TBColor(0xB85CFF), TBColor(0xFF5CC8), TBColor(0x7CF7FF)],

        "stepsNeon": [TBColor(0xFF56D8), TBColor(0x4D8BFF)],
        "stepsLime": [TBColor(0xC6FF3B), TBColor(0x1FD6C4)],
        "stepsSunset": [TBColor(0xFF9A3D), TBColor(0xFF4D6D)],

        "dustEmerald": [TBColor(0x53FFA8), TBColor(0x55B8FF)],
        "dustSunset": [TBColor(0xFFC24A), TBColor(0xFF6B7D)],
        "dustSakura": [TBColor(0xFF85C2), TBColor(0xB9A8FF)],

        "ripplePulse": [TBColor(0xFF405E), TBColor(0xFF8A72), TBColor(0xFFC46B)],
        "rippleRose": [TBColor(0xFF5C8A), TBColor(0xFFB37A), TBColor(0xFFE8A8)],
        "rippleIce": [TBColor(0x4FD8FF), TBColor(0x7FA8FF), TBColor(0xC9F4FF)],
        "stereoTide": [TBColor(0x52D9D2), TBColor(0xF0A36F)],
        "stereoDusk": [TBColor(0xA39AE8), TBColor(0xE69EB3)],
        "stereoSilver": [TBColor(0x9CB8CC), TBColor(0xD9DFE2)],
        "stereoRGB": [TBColor(0xFF3A32), TBColor(0x9B4DFF)],
        "scopeMint": [TBColor(0x45DCC5), TBColor(0xA7F6E2), TBColor(0xE58EC8)],
        "scopeAmber": [TBColor(0xE9B361), TBColor(0xFFE3A0), TBColor(0xF18289)],
        "scopeIce": [TBColor(0x70BFF0), TBColor(0xD1F4FF), TBColor(0xB99CEB)],
        "terrainNight": [TBColor(0x5E4B9F), TBColor(0xBB9BEB), TBColor(0xE1C8FD)],
        "terrainDeep": [TBColor(0x175B85), TBColor(0x4DB6CB), TBColor(0xBEF6F1)],
        "terrainSand": [TBColor(0x9A5837), TBColor(0xE3AD67), TBColor(0xFFE5AD)],
        "traceTrio": [TBColor(0xED8E65), TBColor(0x69CDBE), TBColor(0x8CAFE5)],
        "traceAurora": [TBColor(0x5AE0AE), TBColor(0x57BFD4), TBColor(0xB497E9)],
        "traceNeon": [TBColor(0xF16D98), TBColor(0xDC96E9), TBColor(0x79C6F2)],
        "prismSmoke": [TBColor(0x69509E), TBColor(0xAD80D0), TBColor(0xDDA3C0)],
        "prismIce": [TBColor(0x3C8BA6), TBColor(0x8DD6D5), TBColor(0xD9F6EC)],
        "prismGold": [TBColor(0xA77B4D), TBColor(0xDCC093), TBColor(0xF3E3C9)],
        "grainViolet": [TBColor(0x62CFD0), TBColor(0x9284D7), TBColor(0xC8A7E7)],
        "grainGold": [TBColor(0xC5724D), TBColor(0xE4A963), TBColor(0xF2D6A4)],
        "grainSlate": [TBColor(0x6B879E), TBColor(0xA0B6C5), TBColor(0xD7E0E5)],
        // RGB 流光占位色：实际取色由 ExtendedStyleRenderer.rgbFlowColor 随时间流动，不走这张表。
        "scopeRGB": [TBColor(0xFF3A32), TBColor(0xFFE22E), TBColor(0x18E0E8)],
        "terrainRGB": [TBColor(0x9B4DFF), TBColor(0x2F6BFF), TBColor(0xFF3A32)],
        "traceRGB": [TBColor(0xFF3A32), TBColor(0x36E05A), TBColor(0x2F6BFF)],
        "prismRGB": [TBColor(0xFF8A1F), TBColor(0x18E0E8), TBColor(0x9B4DFF)],
        "grainRGB": [TBColor(0xFF3A32), TBColor(0xFFE22E), TBColor(0x18E0E8)]
    ]
    static func paletteColors(_ mode: String, _ id: String) -> [TBColor] {
        colors[id] ?? colors[defaultPalette[mode] ?? ""] ?? [TBColor(0xFFFFFF)]
    }
}

final class StyleFX {
    private(set) var mode = ""
    private(set) var time: Double = 0
    private var rngState: UInt32 = 0x51F15EED

    private var bandSmooth = [CGFloat](repeating: 0, count: 32)
    private var kickPrev: CGFloat = 0
    private(set) var currentLevel: CGFloat = 0
    private(set) var lowEnergy: CGFloat = 0
    private(set) var highEnergy: CGFloat = 0

    let ecgRate: Double = 150
    private(set) var ecgBuf = [CGFloat](repeating: 0, count: 375)
    private var ecgAcc: Double = 0
    private var ecgTriggers: [(age: Double, amp: CGFloat)] = []
    private var lastEcgBeat: Double = -10

    let auroraN = 128
    private(set) var aurora = [[CGFloat]](repeating: [CGFloat](repeating: 0, count: 128), count: 4)

    let vuN = 48
    private(set) var vuCols = [CGFloat](repeating: 0, count: 48)
    private(set) var vuPeak = [CGFloat](repeating: 0, count: 48)

    let stepN = 16
    private(set) var stepHist = [CGFloat](repeating: 0, count: 15)
    private(set) var stepLive: CGFloat = 0
    private var stepAcc: Double = 0
    private var stepCur: CGFloat = 0
    private let stepDur: Double = 0.145

    struct Particle {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat
        var life: CGFloat, maxLife: CGFloat, size: CGFloat
        var kind: Int, phase: CGFloat, twinkle: CGFloat
    }
    private(set) var particles: [Particle] = []
    private var dustAcc: Double = 0
    private var lastDustBurst: Double = -10

    struct Ring {
        var age: Double, life: Double
        var strength: CGFloat, seed: CGFloat
    }
    private(set) var rings: [Ring] = []
    struct Spark {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat
        var life: CGFloat, maxLife: CGFloat, size: CGFloat, tone: CGFloat
    }
    private(set) var sparks: [Spark] = []
    private(set) var heart: CGFloat = 0
    private var heartVel: CGFloat = 0
    private var lastRippleBeat: Double = -10

    private func rand() -> CGFloat {
        rngState = 0x41C64E6D &* rngState &+ 12345
        return CGFloat((rngState >> 8) & 0xFFFFFF) / CGFloat(0x1000000)
    }
    private func clamp01(_ v: CGFloat) -> CGFloat { min(1, max(0, v)) }

    func activate(_ newMode: String) {
        guard newMode != mode else { return }
        mode = newMode
        reset()
    }

    private func reset() {
        time = 0
        kickPrev = 0
        currentLevel = 0
        lowEnergy = 0
        highEnergy = 0
        for i in 0..<bandSmooth.count { bandSmooth[i] = 0 }
        ecgBuf = [CGFloat](repeating: 0, count: 375)
        ecgAcc = 0
        ecgTriggers.removeAll()
        lastEcgBeat = -10
        for j in 0..<aurora.count { for k in 0..<aurora[j].count { aurora[j][k] = 0 } }
        for i in 0..<vuCols.count { vuCols[i] = 0; vuPeak[i] = 0 }
        for i in 0..<stepHist.count { stepHist[i] = 0 }
        stepLive = 0; stepAcc = 0; stepCur = 0
        particles.removeAll()
        dustAcc = 0; lastDustBurst = -10
        rings.removeAll()
        sparks.removeAll()
        heart = 0; heartVel = 0; lastRippleBeat = -10
    }

    private func bandAt(_ pos: CGFloat) -> CGFloat {
        let p = clamp01(pos) * CGFloat(bandSmooth.count - 1)
        let lo = Int(floor(p)); let hi = min(bandSmooth.count - 1, lo + 1)
        let f = p - CGFloat(lo)
        return bandSmooth[lo] * (1 - f) + bandSmooth[hi] * f
    }
    private func regionMean(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        var sum: CGFloat = 0
        let n = 8
        for i in 0..<n { sum += bandAt(a + (b - a) * CGFloat(i) / CGFloat(n - 1)) }
        return sum / CGFloat(n)
    }

    func update(dt rawDt: Double, bands: [Float], kick rawKick: Float, level rawLevel: Float, size: CGSize) {
        let dt = min(0.05, max(0.001, rawDt))
        let dtc = CGFloat(dt)
        time += dt
        let kick = clamp01(CGFloat(rawKick))
        let level = clamp01(CGFloat(rawLevel))
        let rising = kick > 0.20 && kickPrev <= 0.20
        kickPrev = kick

        for k in 0..<bandSmooth.count {
            let target = k < bands.count ? clamp01(CGFloat(bands[k])) : 0
            let tau: CGFloat = target > bandSmooth[k] ? 0.035 : 0.14
            let a = 1 - exp(-dtc / tau)
            bandSmooth[k] += (target - bandSmooth[k]) * a
        }
        currentLevel += (level - currentLevel) * (1 - exp(-dtc / 0.15))
        lowEnergy = regionMean(0.0, 0.34)
        highEnergy = regionMean(0.70, 1.0)

        switch mode {
        case "ecg": updateECG(dt: dt, kick: kick, rising: rising)
        case "aurora": updateAurora(dt: dt, size: size)
        case "vu": updateVU(dt: dt)
        case "steps": updateSteps(dt: dt, kick: kick)
        case "dust": updateDust(dt: dt, kick: kick, rising: rising, size: size)
        case "ripple": updateRipple(dt: dt, kick: kick, rising: rising, size: size)
        default: break
        }
    }

    private func ecgShape(_ age: Double) -> CGFloat {
        func g(_ c: Double, _ w: Double) -> CGFloat { CGFloat(exp(-pow((age - c) / w, 2))) }
        return g(0.050, 0.013) * 0.10 - g(0.072, 0.009) * 0.18 + g(0.090, 0.0095) * 1.0 - g(0.108, 0.011) * 0.30 + g(0.215, 0.036) * 0.20
    }
    private func updateECG(dt: Double, kick: CGFloat, rising: Bool) {
        if rising && time - lastEcgBeat > 0.13 {
            lastEcgBeat = time
            let amp = max(0.45, min(1.0, kick * 1.15))
            ecgTriggers.append((0.0, amp))
        }
        let sd = 1.0 / ecgRate
        ecgAcc += dt
        while ecgAcc >= sd {
            ecgAcc -= sd
            var v: CGFloat = 0
            for t in ecgTriggers { v += ecgShape(t.age) * t.amp }
            let hi = highEnergy
            v += (sin(CGFloat(time * 62)) * 0.55 + sin(CGFloat(time * 39) + 1.1) * 0.45) * hi * 0.045
            v = max(-0.45, min(1.10, v))
            ecgBuf.removeFirst()
            ecgBuf.append(v)
            for i in ecgTriggers.indices { ecgTriggers[i].age += sd }
            ecgTriggers.removeAll { $0.age > 0.42 }
        }
    }

    private func updateAurora(dt: Double, size: CGSize) {
        let starts: [CGFloat] = [0.28, 0.06, 0.0, 0.12]
        let spans: [CGFloat] = [0.62, 0.86, 1.0, 0.8]
        let tau: [CGFloat] = [0.09, 0.08, 0.06, 0.05]
        for j in 0..<4 {
            let a = 1 - exp(-CGFloat(dt) / tau[j])
            for k in 0..<auroraN {
                let u = CGFloat(k) / CGFloat(auroraN - 1)
                let target = clamp01(bandAt(starts[j] + u * spans[j]))
                aurora[j][k] += (target - aurora[j][k]) * a
            }
        }
    }

    private func updateVU(dt: Double) {
        for i in 0..<vuN {
            let pos = CGFloat(i) / CGFloat(vuN - 1)
            let raw = clamp01(bandAt(pos))
            let target = min(1, pow(raw, 0.70) * 1.25)
            let tau: CGFloat = target > vuCols[i] ? 0.028 : 0.11
            vuCols[i] += (target - vuCols[i]) * (1 - exp(-CGFloat(dt) / tau))
            if vuCols[i] >= vuPeak[i] { vuPeak[i] = vuCols[i] }
            else { vuPeak[i] = max(vuCols[i], vuPeak[i] - CGFloat(dt) * 0.42) }
        }
    }

    private func updateSteps(dt: Double, kick: CGFloat) {
        stepCur = max(stepCur, kick)
        stepAcc += dt
        while stepAcc >= stepDur {
            stepAcc -= stepDur
            stepHist.removeFirst()
            stepHist.append(max(stepCur, lowEnergy * 0.25))
            stepCur = 0
        }
        stepLive = max(stepCur, lowEnergy * 0.25)
    }

    private func updateDust(dt: Double, kick: CGFloat, rising: Bool, size: CGSize) {
        guard size.width > 10, size.height > 4 else { return }
        if rising && time - lastDustBurst > 0.11 {
            lastDustBurst = time
            let strength = max(0.35, min(1, kick * 1.12))
            let count = Int(6 + 18 * strength)
            for _ in 0..<count {
                let px = size.width * (0.03 + 0.56 * pow(rand(), 1.25))
                let py = size.height * (0.08 + 0.28 * rand())
                let life = CGFloat(0.65 + 0.9 * Double(rand()))
                let p = Particle(x: px, y: py,
                                 vx: (rand() - 0.42) * 34,
                                 vy: (14 + 46 * rand()) * (0.55 + 0.55 * strength),
                                 life: life, maxLife: life,
                                 size: (1.0 + 2.1 * rand()) * (0.7 + 0.5 * strength),
                                 kind: 0, phase: 6.283 * rand(), twinkle: 0)
                particles.append(p)
            }
        }
        let rate = highEnergy * highEnergy * 55 + min(1, currentLevel) * 8
        dustAcc += dt * Double(rate)
        while dustAcc >= 1 {
            dustAcc -= 1
            let px = min(size.width - 3, size.width * (0.30 + 0.68 * rand()))
            let py = size.height * rand()
            let life = CGFloat(1.1 + 1.9 * Double(rand()))
            let p = Particle(x: px, y: py,
                             vx: (rand() - 0.5) * 10,
                             vy: 2 + 8 * rand(),
                             life: life, maxLife: life,
                             size: 0.45 + 1.05 * rand(),
                             kind: 1, phase: 6.283 * rand(), twinkle: 2.2 + 3.5 * rand())
            particles.append(p)
        }
        let dtc = CGFloat(dt)
        for i in particles.indices {
            particles[i].life -= dtc
            particles[i].x += particles[i].vx * dtc + sin(CGFloat(time) * 1.8 + particles[i].phase) * dtc * (particles[i].kind == 1 ? 4 : 6)
            particles[i].y += particles[i].vy * dtc
            particles[i].vy *= (1 - 0.35 * dtc)
        }
        particles.removeAll { $0.life <= 0 || $0.x < -6 || $0.x > size.width + 6 || $0.y > size.height + 10 }
        if particles.count > 260 { particles.removeFirst(particles.count - 260) }
    }

    private func updateRipple(dt: Double, kick: CGFloat, rising: Bool, size: CGSize) {
        if rising && time - lastRippleBeat > 0.13 {
            lastRippleBeat = time
            let strength = max(0.45, min(1.0, kick * 1.1))
            heartVel += 13 * strength
            rings.append(Ring(age: 0, life: 1.35 + 0.30 * Double(rand()), strength: strength, seed: rand()))
            if strength > 0.58 {
                rings.append(Ring(age: -0.12, life: 1.10 + 0.25 * Double(rand()), strength: strength * 0.55, seed: rand()))
            }
            if rings.count > 8 { rings.removeFirst(rings.count - 8) }
            let s = max(8, size.height) / 30
            let centerX = size.width / 2, centerY = size.height / 2
            let bw = max(44 * s, size.width * 0.07)
            let count = 8 + Int(10 * strength)
            for _ in 0..<count {
                let ang = rand() * 6.283
                let x = centerX + cos(ang) * bw * 0.46
                let y = centerY + sin(ang) * 5.0 * s
                let speed = (26 + 92 * rand()) * (0.7 + 0.45 * strength)
                let life = CGFloat(0.35 + 0.45 * Double(rand()))
                sparks.append(Spark(x: x, y: y, vx: cos(ang) * speed, vy: sin(ang) * speed * 0.55,
                                    life: life, maxLife: life, size: 0.55 + 1.0 * rand(), tone: rand()))
            }
            if sparks.count > 90 { sparks.removeFirst(sparks.count - 90) }
        }
        let k: CGFloat = 165
        let c: CGFloat = 9.5
        let acc = -k * heart - c * heartVel
        heartVel += acc * CGFloat(dt)
        heart += heartVel * CGFloat(dt)
        if heart < -0.30 { heart = -0.30; heartVel = max(0, heartVel) }
        if heart > 1.30 { heart = 1.30 }
        for i in rings.indices { rings[i].age += dt }
        rings.removeAll { $0.age > $0.life }
        let dtc = CGFloat(dt)
        for i in sparks.indices {
            sparks[i].life -= dtc
            sparks[i].x += sparks[i].vx * dtc
            sparks[i].y += sparks[i].vy * dtc
            sparks[i].vx *= (1 - 1.9 * dtc)
            sparks[i].vy *= (1 - 1.3 * dtc)
        }
        sparks.removeAll { $0.life <= 0 || $0.x < -4 || $0.x > size.width + 4 || $0.y < -4 || $0.y > size.height + 4 }
    }
}

enum StyleRenderer {
    static func draw(mode: String, palette: String, fx: StyleFX, in bounds: CGRect, brightness: CGFloat) {
        guard bounds.width > 10, bounds.height > 1 else { return }
        let cols = StyleCatalog.paletteColors(mode, palette)
        switch mode {
        case "ecg": drawECG(cols, fx: fx, in: bounds, brightness: brightness)
        case "aurora": drawAurora(cols, fx: fx, in: bounds, brightness: brightness)
        case "vu": drawVU(cols, fx: fx, in: bounds, brightness: brightness)
        case "steps": drawSteps(cols, fx: fx, in: bounds, brightness: brightness)
        case "dust": drawDust(cols, fx: fx, in: bounds, brightness: brightness)
        case "ripple": drawRipple(cols, fx: fx, in: bounds, brightness: brightness)
        default: break
        }
    }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        NSRect(x: x, y: y, width: w, height: h).fill()
    }

    private static func strokeSegment(_ pts: [CGPoint], from: Int, to: Int, color: NSColor, width: CGFloat) {
        guard to > from, from >= 0, to < pts.count else { return }
        let p = NSBezierPath()
        p.move(to: pts[from])
        for i in (from + 1)...to { p.line(to: pts[i]) }
        p.lineWidth = width
        p.lineCapStyle = .round
        p.lineJoinStyle = .round
        color.setStroke()
        p.stroke()
    }

    private static func drawECG(_ cols: [TBColor], fx: StyleFX, in rect: CGRect, brightness: CGFloat) {
        guard cols.count >= 2 else { return }
        let line = cols[0], head = cols[1]
        let w = rect.width, h = rect.height
        let s = h / 30
        let n = fx.ecgBuf.count
        let baseY = rect.minY + h * 0.56
        let amp = h * 0.37
        var pts = [CGPoint]()
        pts.reserveCapacity(n)
        for i in 0..<n {
            let v = fx.ecgBuf[i]
            let x = rect.minX + CGFloat(i) / CGFloat(n - 1) * w
            let y = min(rect.maxY - 2.0 * s, max(rect.minY + 2.0 * s, baseY + v * amp))
            pts.append(CGPoint(x: x, y: y))
        }
        let glow = NSBezierPath()
        glow.move(to: pts[0])
        for i in 1..<n { glow.line(to: pts[i]) }
        glow.lineWidth = 4.0 * s
        glow.lineCapStyle = .round
        glow.lineJoinStyle = .round
        line.ns(0.15 * brightness, brightness).setStroke()
        glow.stroke()
        let chunks = 6
        for c in 0..<chunks {
            let from = c * (n - 1) / chunks
            let to = (c + 1) * (n - 1) / chunks
            let t = (CGFloat(c) + 1) / CGFloat(chunks)
            let alpha = (0.14 + 0.86 * pow(t, 1.7)) * brightness
            strokeSegment(pts, from: from, to: to, color: line.ns(alpha, brightness), width: 1.7 * s)
        }
        if let last = pts.last {
            head.ns(0.28 * brightness, brightness).setFill()
            oval(last.x - 5.0 * s, last.y - 5.0 * s, 10.0 * s, 10.0 * s)
            head.ns(0.98 * brightness, brightness).setFill()
            oval(last.x - 2.0 * s, last.y - 2.0 * s, 4.0 * s, 4.0 * s)
        }
    }

    private static func drawAurora(_ cols: [TBColor], fx: StyleFX, in rect: CGRect, brightness: CGFloat) {
        guard cols.count >= 4 else { return }
        let w = rect.width, h = rect.height
        let s = h / 30
        struct Spec {
            let color: TBColor; let center: CGFloat; let dir: CGFloat; let gain: CGFloat
            let wave: CGFloat; let freq: CGFloat; let speed: CGFloat; let phase: CGFloat
            let thickBase: CGFloat; let thickGain: CGFloat; let fillAlpha: CGFloat
            let edge: CGFloat; let edgeAlpha: CGFloat
        }
        let specs: [Spec] = [
            Spec(color: cols[0], center: 0.52, dir: -1, gain: 0.62, wave: 0.090, freq: 2.6, speed: 0.80, phase: 0.4, thickBase: 0.10, thickGain: 0.28, fillAlpha: 0.32, edge: 1.2, edgeAlpha: 0.80),
            Spec(color: cols[1], center: 0.34, dir: 1, gain: 0.55, wave: 0.120, freq: 1.9, speed: 1.15, phase: 2.1, thickBase: 0.08, thickGain: 0.22, fillAlpha: 0.36, edge: 1.5, edgeAlpha: 0.86),
            Spec(color: cols[2], center: 0.62, dir: -1, gain: 0.72, wave: 0.100, freq: 3.3, speed: 0.95, phase: 4.0, thickBase: 0.11, thickGain: 0.30, fillAlpha: 0.42, edge: 1.7, edgeAlpha: 0.92),
            Spec(color: cols[3], center: 0.40, dir: 1, gain: 0.60, wave: 0.130, freq: 2.3, speed: 1.35, phase: 5.3, thickBase: 0.08, thickGain: 0.24, fillAlpha: 0.48, edge: 2.0, edgeAlpha: 0.98)
        ]
        let n = fx.auroraN
        let t = CGFloat(fx.time)
        let lo = rect.minY + 2.0 * s
        let hi = rect.maxY - 2.0 * s
        for j in 0..<4 {
            let spec = specs[j]
            let data = fx.aurora[j]
            var sm = [CGFloat](repeating: 0, count: n)
            for k in 0..<n {
                let a = data[max(0, k - 2)], b = data[max(0, k - 1)], c = data[k]
                let d = data[min(n - 1, k + 1)], e = data[min(n - 1, k + 2)]
                sm[k] = (a + 2 * b + 3 * c + 2 * d + e) / 9
            }
            var tops = [CGPoint]()
            var bots = [CGPoint]()
            tops.reserveCapacity(n)
            bots.reserveCapacity(n)
            for k in 0..<n {
                let u = CGFloat(k) / CGFloat(n - 1)
                let e = sm[k]
                let wave = sin(u * 2 * .pi * spec.freq + t * spec.speed + spec.phase) * spec.wave
                    + sin(u * 2 * .pi * spec.freq * 1.7 - t * spec.speed * 0.6 + spec.phase * 2) * spec.wave * 0.35
                let yc = rect.minY + h * (spec.center + spec.dir * (e - 0.30) * spec.gain) + h * wave
                let thick = h * (spec.thickBase + spec.thickGain * e)
                var yTop = yc + thick / 2
                var yBot = yc - thick / 2
                if yTop > hi { yTop = hi }
                if yBot < lo { yBot = lo }
                if yBot > hi - 1 * s { yBot = hi - 1 * s }
                if yTop < lo + 1 * s { yTop = lo + 1 * s }
                if yTop < yBot + 0.6 * s {
                    yTop = min(hi, yBot + 0.6 * s)
                    if yTop - 0.6 * s < lo { yBot = min(hi - 0.6 * s, yTop - 0.6 * s) }
                }
                let x = rect.minX + u * w
                tops.append(CGPoint(x: x, y: yTop))
                bots.append(CGPoint(x: x, y: yBot))
            }
            let path = NSBezierPath()
            path.move(to: tops[0])
            for p in tops.dropFirst() { path.line(to: p) }
            for p in bots.reversed() { path.line(to: p) }
            path.close()
            spec.color.ns(spec.fillAlpha * brightness, brightness).setFill()
            path.fill()
            let edge = NSBezierPath()
            edge.move(to: tops[0])
            for p in tops.dropFirst() { edge.line(to: p) }
            edge.lineCapStyle = .round
            edge.lineJoinStyle = .round
            let glow = edge.copy() as! NSBezierPath
            glow.lineWidth = spec.edge * 4.2 * s
            spec.color.ns(0.14 * brightness, brightness).setStroke()
            glow.stroke()
            edge.lineWidth = spec.edge * s
            spec.color.ns(spec.edgeAlpha * brightness, brightness).setStroke()
            edge.stroke()
        }
    }

    private static func drawVU(_ cols: [TBColor], fx: StyleFX, in rect: CGRect, brightness: CGFloat) {
        guard cols.count >= 3 else { return }
        let c1 = cols[0], c2 = cols[1], peakC = cols[2]
        let w = rect.width, h = rect.height
        let s = h / 30
        let rows = 5
        let padX = 14 * s
        let pitchX = (w - 2 * padX) / CGFloat(fx.vuN - 1)
        let bottomY = 5.0 * s
        let stepY = (h - 10 * s) / CGFloat(rows - 1)
        let r = min(2.05 * s, stepY * 0.42)
        for i in 0..<fx.vuN {
            let u = CGFloat(i) / CGFloat(fx.vuN - 1)
            let x = rect.minX + padX + CGFloat(i) * pitchX
            let col = c1.mix(c2, u)
            let litF = clamp(fx.vuCols[i]) * CGFloat(rows)
            var full = Int(floor(litF))
            let frac = litF - CGFloat(full)
            if full > rows { full = rows }
            for row in 0..<rows {
                let y = rect.minY + bottomY + CGFloat(row) * stepY
                if row < full {
                    col.ns(0.96 * brightness, brightness).setFill()
                    oval(x - r, y - r, r * 2, r * 2)
                } else if row == full && frac > 0.06 && row < rows {
                    let a = 0.22 + 0.72 * frac
                    let rr = r * (0.72 + 0.28 * frac)
                    col.ns(a * brightness, brightness).setFill()
                    oval(x - rr, y - rr, rr * 2, rr * 2)
                } else {
                    NSColor(calibratedWhite: 1, alpha: 0.10 * brightness).setFill()
                    oval(x - r * 0.82, y - r * 0.82, r * 1.64, r * 1.64)
                }
            }
            let curDots = clamp(fx.vuCols[i]) * CGFloat(rows)
            let peakDots = clamp(fx.vuPeak[i]) * CGFloat(rows)
            if peakDots - curDots > 0.42 {
                let prow = min(rows - 1, max(0, Int(peakDots - 0.0001)))
                let y = rect.minY + bottomY + CGFloat(prow) * stepY
                peakC.ns(0.45 * brightness, brightness).setFill()
                oval(x - 2.65 * s, y - 2.65 * s, 5.3 * s, 5.3 * s)
                peakC.ns(0.98 * brightness, brightness).setFill()
                oval(x - 1.9 * s, y - 1.9 * s, 3.8 * s, 3.8 * s)
            }
        }
    }

    private static func clamp(_ v: CGFloat) -> CGFloat { min(1, max(0, v)) }

    private static func drawSteps(_ cols: [TBColor], fx: StyleFX, in rect: CGRect, brightness: CGFloat) {
        guard cols.count >= 2 else { return }
        let strong = cols[0], normal = cols[1]
        let w = rect.width, h = rect.height
        let s = h / 30
        let n = 16
        let side = 14 * s
        let gap = 6 * s
        let cellW = (w - 2 * side - CGFloat(n - 1) * gap) / CGFloat(n)
        let trackH = h - 8 * s
        let trackY = rect.minY + 4 * s
        var vals = fx.stepHist
        vals.append(fx.stepLive)
        for i in 0..<n {
            let x = rect.minX + side + CGFloat(i) * (cellW + gap)
            let track = NSRect(x: x, y: trackY, width: cellW, height: trackH)
            NSColor(calibratedWhite: 1, alpha: 0.055 * brightness).setFill()
            NSBezierPath(roundedRect: track, xRadius: 5 * s, yRadius: 5 * s).fill()
            NSColor(calibratedWhite: 1, alpha: 0.10 * brightness).setStroke()
            let bp = NSBezierPath(roundedRect: track.insetBy(dx: 0.5, dy: 0.5), xRadius: 4.5 * s, yRadius: 4.5 * s)
            bp.lineWidth = 1
            bp.stroke()
            let val = clamp(vals[i])
            guard val > 0.02 else { continue }
            let isStrong = val >= 0.56
            let fresh = 0.55 + 0.45 * CGFloat(i + 1) / CGFloat(n)
            let innerW = cellW - 8 * s
            let bh = 3 * s + (trackH - 7 * s) * val
            let bar = NSRect(x: x + 4 * s, y: trackY + 2.5 * s, width: innerW, height: bh)
            let col = isStrong ? strong : normal
            if isStrong {
                col.ns(0.20 * fresh * brightness, brightness).setFill()
                NSBezierPath(roundedRect: bar.insetBy(dx: -1.5 * s, dy: -1.5 * s), xRadius: 6 * s, yRadius: 6 * s).fill()
            }
            col.ns((isStrong ? 0.98 : 0.84) * fresh * brightness, brightness).setFill()
            let rad = min(innerW / 2, 4.5 * s)
            NSBezierPath(roundedRect: bar, xRadius: rad, yRadius: rad).fill()
        }
    }

    private static func drawDust(_ cols: [TBColor], fx: StyleFX, in rect: CGRect, brightness: CGFloat) {
        guard cols.count >= 2 else { return }
        let burstC = cols[0], dustC = cols[1]
        let s = rect.height / 30
        let t = CGFloat(fx.time)
        for p in fx.particles {
            let prog = clamp(1 - p.life / max(0.001, p.maxLife))
            let fadeIn = min(1, prog * 7)
            let fadeOut = pow(max(0, 1 - prog), 0.85)
            var alpha = fadeIn * fadeOut
            if p.kind == 1 { alpha *= 0.55 + 0.45 * sin(t * p.twinkle + p.phase) }
            if alpha <= 0.004 { continue }
            let col = p.kind == 0 ? burstC : dustC
            let r = p.size * s
            let px = rect.minX + p.x, py = rect.minY + p.y
            col.ns(0.20 * alpha * brightness, brightness).setFill()
            oval(px - r * 2.3, py - r * 2.3, r * 4.6, r * 4.6)
            col.ns(0.95 * alpha * brightness, brightness).setFill()
            oval(px - r, py - r, r * 2, r * 2)
        }
    }

    private static func ripplePath(cx: CGFloat, cy: CGFloat, width: CGFloat, height: CGFloat, phase: CGFloat, wobble: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        let r = max(1, height / 2)
        let L = max(0, width / 2 - r)
        let arc = CGFloat.pi * r
        let total = 4 * L + 2 * arc
        let count = 140
        for i in 0..<count {
            let q = CGFloat(i) / CGFloat(count)
            let d = q * total
            var px: CGFloat = 0, py: CGFloat = 0, nx: CGFloat = 0, ny: CGFloat = 0
            if d < 2 * L {
                px = -L + d; py = r; nx = 0; ny = 1
            } else if d < 2 * L + arc {
                let ang = CGFloat.pi / 2 - (d - 2 * L) / r
                px = L + r * cos(ang); py = r * sin(ang); nx = cos(ang); ny = sin(ang)
            } else if d < 4 * L + arc {
                let t = d - (2 * L + arc)
                px = L - t; py = -r; nx = 0; ny = -1
            } else {
                let ang = -CGFloat.pi / 2 - (d - (4 * L + arc)) / r
                px = -L + r * cos(ang); py = r * sin(ang); nx = cos(ang); ny = sin(ang)
            }
            let wob = wobble * (sin(2 * .pi * 2 * q + phase) * 0.65 + sin(2 * .pi * 3 * q - phase * 1.6 + 1.1) * 0.35)
            let X = cx + px + nx * wob
            let Y = cy + py + ny * wob
            if i == 0 { path.move(to: CGPoint(x: X, y: Y)) } else { path.line(to: CGPoint(x: X, y: Y)) }
        }
        path.close()
        path.lineJoinStyle = .round
        return path
    }

    private static func drawRipple(_ cols: [TBColor], fx: StyleFX, in rect: CGRect, brightness: CGFloat) {
        guard cols.count >= 3 else { return }
        let coreC = cols[0], halo = cols[1], accent = cols[2]
        let w = rect.width, h = rect.height
        let s = h / 30
        let cx = rect.minX + w / 2
        let cy = rect.minY + h / 2
        let white = TBColor(0xFFFFFF)
        for ring in fx.rings.sorted(by: { $0.age > $1.age }) where ring.age >= 0 {
            let u = clamp(CGFloat(min(1, max(0, ring.age / ring.life))))
            let expand = 1 - pow(1 - u, 2.1)
            let wR = 38 * s + (w * 1.06 - 38 * s) * expand
            let hR = 6 * s + (h * 0.98 - 6 * s) * expand
            let alphaBase = min(1, ring.strength * pow(1 - u, 1.25))
            if alphaBase < 0.02 { continue }
            let col = coreC.mix(halo, min(1, u * 1.1)).mix(accent, 0.35 * u * u)
            let lineW = (1.0 + 1.5 * (1 - u)) * s * (0.75 + 0.25 * ring.strength)
            let wob = 1.9 * s * (0.30 + 0.70 * sin(u * CGFloat.pi))
            let phase = ring.seed * 6.283 + CGFloat(ring.age) * 2.4
            let path = ripplePath(cx: cx, cy: cy, width: wR, height: hR, phase: phase, wobble: wob)
            path.lineWidth = lineW * 4.2
            col.ns(0.12 * alphaBase * brightness, brightness).setStroke()
            path.stroke()
            path.lineWidth = lineW * 2.0
            col.ns(0.30 * alphaBase * brightness, brightness).setStroke()
            path.stroke()
            path.lineWidth = lineW
            col.ns(0.92 * alphaBase * brightness, brightness).setStroke()
            path.stroke()
        }
        for sp in fx.sparks {
            let prog = clamp(1 - sp.life / max(0.001, sp.maxLife))
            let alpha = sin(CGFloat.pi * min(1, prog)) * 0.85
            if alpha <= 0.01 { continue }
            let col = coreC.mix(accent, sp.tone * 0.8)
            let r = sp.size * s
            let x = rect.minX + sp.x, y = rect.minY + sp.y
            col.ns(0.20 * alpha * brightness, brightness).setFill()
            oval(x - r * 2.4, y - r * 2.4, r * 4.8, r * 4.8)
            col.ns(0.95 * alpha * brightness, brightness).setFill()
            oval(x - r, y - r, r * 2, r * 2)
        }
        let beat = max(-0.30, min(1.30, fx.heart))
        let lvl = clamp(fx.currentLevel)
        let breathe = sin(CGFloat(fx.time) * 2.0) * 0.028
        let baseW = max(44 * s, w * 0.07)
        let baseH = 10.5 * s
        let cw = baseW * (1 + 0.36 * beat + breathe + 0.05 * lvl)
        let ch = baseH * (1 + 0.22 * beat - breathe * 0.6) * (1 + 0.04 * lvl)
        let heat = clamp(beat)
        let heartCol = coreC.mix(accent, 0.30 * heat)
        let coreAlpha = min(1, 0.62 + 0.30 * min(1, lvl * 2.5) + 0.08 * heat)
        let t = CGFloat(fx.time)
        let pulsePhase = t * 0.9
        let wobAmp = (0.55 + 1.15 * heat) * s
        let halo1 = ripplePath(cx: cx, cy: cy, width: cw + 13 * s, height: ch + 11 * s, phase: pulsePhase, wobble: wobAmp * 1.7)
        heartCol.ns(0.10 * brightness, brightness).setFill()
        halo1.fill()
        let halo2 = ripplePath(cx: cx, cy: cy, width: cw + 5.5 * s, height: ch + 5.0 * s, phase: pulsePhase + 1.2, wobble: wobAmp * 1.25)
        heartCol.ns(0.20 * brightness, brightness).setFill()
        halo2.fill()
        let coreBlob = ripplePath(cx: cx, cy: cy, width: cw, height: ch, phase: pulsePhase + 0.4, wobble: wobAmp)
        heartCol.ns(coreAlpha * brightness, brightness).setFill()
        coreBlob.fill()
        let hiBlob = ripplePath(cx: cx, cy: cy, width: cw * 0.58, height: ch * 0.42, phase: pulsePhase + 0.9, wobble: wobAmp * 0.45)
        heartCol.mix(white, 0.55).ns((0.10 + 0.14 * min(1, lvl * 2)) * coreAlpha * brightness, brightness).setFill()
        hiBlob.fill()
    }
}
