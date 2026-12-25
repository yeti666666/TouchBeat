import Foundation
func run(_ frequency: Float, _ amplitude: Float) -> Metrics {
    let a = Analyzer(), rate: Float = 48000, count = 8192
    var data = (0..<count).map { amplitude * sin(2 * Float.pi * frequency * Float($0) / rate) }
    data.withUnsafeMutableBufferPointer { p in a.consume(p.baseAddress!, frames: count, channels: 1, sampleRate: Double(rate)) }
    return a.latest()
}
let silence = run(80, 0)
let bass = run(80, 0.1)
let treble = run(1000, 0.1)
print("silence level=\(silence.level) bass=\(silence.bass)")
print("80Hz level=\(bass.level) bass=\(bass.bass)")
print("1kHz level=\(treble.level) bass=\(treble.bass)")
precondition(silence.level == 0 && silence.bass == 0)
precondition(bass.level > 0.06 && bass.bass > treble.bass * 4)
let meter = Meter()
for i in 0..<120 { let t=Double(i)/60; meter.update(metrics: Metrics(level: 0.08, bass: 0.02, kick: 0, timestamp: t), now: t, dt: 1/60, sensitivity: 1, bassBoost: 1, release: 0.19) }
let high = meter.value
for i in 0..<180 { let t=2+Double(i)/60; meter.update(metrics: Metrics(level: 0, bass: 0, kick: 0, timestamp: t), now: t, dt: 1/60, sensitivity: 1, bassBoost: 1, release: 0.19) }
print("meter audible=\(high) silence=\(meter.value)")
precondition(high > 0.15 && meter.value == 0)
print("signal checks passed")
