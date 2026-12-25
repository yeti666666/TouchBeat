import Foundation
let analyzer = Analyzer(), meter = Meter()
let rate = 48000.0, step = 480, period = 0.4
var minima = [Float](repeating: 1, count: 5), maxima = [Float](repeating: 0, count: 5)
let start = ProcessInfo.processInfo.systemUptime
for block in 0..<200 {
    let t = Double(block * step) / rate
    let phase = t.truncatingRemainder(dividingBy: period)
    var pcm = (0..<step).map { i -> Float in
        let tm = t + Double(i) / rate
        let p = tm.truncatingRemainder(dividingBy: period)
        let kick = 0.30 * exp(-p / 0.065) * sin(2 * Double.pi * 75 * tm)
        return Float(kick + 0.012 * sin(2 * Double.pi * 330 * tm))
    }
    pcm.withUnsafeMutableBufferPointer { b in analyzer.consume(b.baseAddress!, frames: step, channels: 1, sampleRate: rate) }
    let now = ProcessInfo.processInfo.systemUptime
    meter.update(metrics: analyzer.latest(), now: now, dt: 0.01, sensitivity: 1, bassBoost: 1, release: 0.19)
    let beat = min(4, Int(t/period))
    if phase < 0.14 { maxima[beat] = max(maxima[beat], meter.value) }
    if phase > 0.26 { minima[beat] = min(minima[beat], meter.value) }
    Thread.sleep(forTimeInterval: max(0, start+t+0.01-ProcessInfo.processInfo.systemUptime))
}
for i in 0..<5 { print("beat \(i+1): peak=\(String(format: "%.3f", maxima[i])) prebeat=\(String(format: "%.3f", minima[i]))") }
precondition(zip(maxima, minima).filter { $0 > $1 + 0.07 }.count >= 4)
print("150 BPM synthesized impulse checks passed")
