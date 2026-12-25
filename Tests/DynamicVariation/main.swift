import Foundation
func test(freq: Double, background: Double, beatsPerMinute: Double) -> Int {
    let analyzer = Analyzer(), sr = 48000.0, frames = 480, base = 10.0, period = 60.0/beatsPerMinute
    var peaks = [Float](repeating: 0, count: 8)
    for block in 0..<Int(8*period*100) {
        let t=Double(block)*0.01, phase=t.truncatingRemainder(dividingBy: period), idx=min(7,Int(t/period))
        var pcm = (0..<frames).map { i -> Float in
            let x=t+Double(i)/sr, p=x.truncatingRemainder(dividingBy: period)
            let kick=0.25*exp(-p/0.055)*sin(2 * .pi * freq * x)
            let bed=background * (sin(2 * .pi * 550 * x)+0.4*sin(2 * .pi * 1100 * x))
            return Float(kick+bed)
        }
        pcm.withUnsafeMutableBufferPointer { analyzer.consume($0.baseAddress!, frames: frames, channels: 1, sampleRate: sr, testTime: base+t) }
        if phase < 0.1 { peaks[idx] = max(peaks[idx], analyzer.latest().pulse(mode: "dynamic", bassBoost: 1)) }
    }
    return peaks.filter { $0 >= 0.3 }.count
}
for hz in [60.0, 90.0, 125.0, 155.0] {
    for bed in [0.12,0.20,0.28] {
        let hits = test(freq: hz, background: bed, beatsPerMinute: 150)
        print("kick \(Int(hz)) Hz / bed \(bed): \(hits)/8")
        precondition(hits == 8, "Dynamic kick onset missed")
        
    }
}
