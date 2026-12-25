import Foundation
let analyzer = Analyzer(), meter = Meter()
let sr = 48000.0, count = 480, period = 0.4, base = 10.0
var beatRatio: Float = 0, voiceRatio: Float = 0
var dynamicBeat = [Float](repeating: 0, count: 6)
var dynamicVoice = [Float](repeating: 0, count: 6)
var beatHit = [Float](repeating: 0, count: 6)
var vocalHit = [Float](repeating: 0, count: 6)
var beatMeter = [Float](repeating: 0, count: 6)
var vocalMeter = [Float](repeating: 0, count: 6)
for block in 0..<240 {
    let t = Double(block * count)/sr, phase = t.truncatingRemainder(dividingBy: period), idx = min(5, Int(t/period))
    let voicePhase = phase - 0.20
    var pcm = (0..<count).map { i -> Float in
        let ti = t + Double(i)/sr, p = ti.truncatingRemainder(dividingBy: period)
        let beat = 0.32 * exp(-p/0.055) * sin(2 * .pi * 75 * ti)
        let vp = p - 0.20
        let env = (vp >= 0 && vp < 0.10) ? sin(.pi * vp / 0.10) : 0
        let voiced = 0.19 * env * (sin(2 * .pi * 180 * ti) + 0.5 * sin(2 * .pi * 360 * ti) + 0.25 * sin(2 * .pi * 720 * ti))
        let bed = 0.012 * sin(2 * .pi * 1000 * ti)
        return Float(beat + voiced + bed)
    }
    pcm.withUnsafeMutableBufferPointer { p in analyzer.consume(p.baseAddress!, frames: count, channels: 1, sampleRate: sr, testTime: base+t) }
    let m = analyzer.latest()
    meter.update(metrics: m, now: base+t, dt: 0.01, sensitivity: 1, bassBoost: 1, release: 0.12)
    if phase < 0.10 && m.level > 0.01 { beatRatio = max(beatRatio, m.bass / m.level) }
    if voicePhase >= 0 && voicePhase < 0.10 && m.level > 0.01 { voiceRatio = max(voiceRatio, m.bass / m.level) }
    if phase < 0.12 { dynamicBeat[idx] = max(dynamicBeat[idx], m.dynamicKick) }
    if voicePhase >= 0 && voicePhase < 0.12 { dynamicVoice[idx] = max(dynamicVoice[idx], m.dynamicKick) }
    if phase < 0.12 { beatHit[idx] = max(beatHit[idx], m.kick); beatMeter[idx] = max(beatMeter[idx], meter.value) }
    if voicePhase >= 0 && voicePhase < 0.12 { vocalHit[idx] = max(vocalHit[idx], m.kick); vocalMeter[idx] = max(vocalMeter[idx], meter.value) }
}
for i in 0..<6 { print("cycle \(i+1) kick transient=\(String(format:"%.2f",beatHit[i])) bar=\(String(format:"%.2f",beatMeter[i])) voice transient=\(String(format:"%.2f",vocalHit[i])) bar=\(String(format:"%.2f",vocalMeter[i]))") }

print("bass-to-rms peak ratios beat=\(beatRatio) voice=\(voiceRatio)")

precondition(beatHit.allSatisfy { $0 > 0.5 }, "Synthetic kick onset missed")
precondition(vocalHit.allSatisfy { $0 < 0.3 }, "Synthetic voice falsely triggered kick")
print("Synthetic beat and voice discrimination checks passed")

print("Dynamic beat onset peaks: \(dynamicBeat)")
print("Dynamic voice onset peaks: \(dynamicVoice)")
precondition(dynamicBeat.allSatisfy { $0 > 0.4 }, "Missed synthetic beat")

precondition(dynamicVoice.allSatisfy { $0 < 0.3 }, "Synthetic voice falsely triggered dynamic beat")
print("Dynamic beat and voice comparison passed")
