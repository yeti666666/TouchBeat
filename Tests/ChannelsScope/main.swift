import Foundation
let rate = 48000.0, frames = 16384
let left = (0..<frames).map { Float(0.30 * sin(2 * .pi * 220 * Double($0) / rate)) }
let right = (0..<frames).map { Float(0.10 * sin(2 * .pi * 220 * Double($0) / rate)) }
var interleaved = [Float](); interleaved.reserveCapacity(frames * 2)
for i in 0..<frames { interleaved.append(left[i]); interleaved.append(right[i]) }
let stereo = Analyzer(); stereo.setScopeEnabled(true)
interleaved.withUnsafeBufferPointer { stereo.consume($0.baseAddress!, frames: frames, channels: 2, sampleRate: rate, testTime: 10) }
let a = stereo.latest()
precondition(a.stereoAvailable && abs(a.leftRMS - 0.2121) < 0.003 && abs(a.rightRMS - 0.0707) < 0.003, "Interleaved channels are incorrect")
precondition(a.scopeMin.count == 128 && a.scopeMax.count == 128 && a.scopeHighFirst.count == 128 && (a.scopeMax.max() ?? 0) > 0.1 && (a.scopeMin.min() ?? 0) < -0.1, "Scope must reflect captured audio")
let planar = Analyzer()
left.withUnsafeBufferPointer { l in right.withUnsafeBufferPointer { r in planar.consume(l.baseAddress!, frames: frames, channels: 1, sampleRate: rate, testTime: 10, planarRight: r.baseAddress!) } }
let b = planar.latest()
precondition(b.stereoAvailable && abs(a.leftRMS - b.leftRMS) < 0.0001 && abs(a.rightRMS - b.rightRMS) < 0.0001 && abs(a.level - b.level) < 0.0001, "Planar and interleaved differ")
let mono = Analyzer(); left.withUnsafeBufferPointer { mono.consume($0.baseAddress!, frames: frames, channels: 1, sampleRate: rate, testTime: 10) }
let m = mono.latest()
precondition(!m.stereoAvailable && abs(m.leftRMS - m.rightRMS) < 0.0001, "Mono must be mirrored")
stereo.setScopeEnabled(false)
precondition(stereo.latest().scopeMin.isEmpty && stereo.latest().scopeMax.isEmpty && stereo.latest().scopeHighFirst.isEmpty, "Scope data must clear when leaving mode")
stereo.setScopeEnabled(true)
let silence = [Float](repeating:0,count:frames*2)
silence.withUnsafeBufferPointer { stereo.consume($0.baseAddress!, frames: frames, channels: 2, sampleRate: rate, testTime: 11) }
let z = stereo.latest()
precondition((z.scopeMax.max() ?? 0) == 0 && (z.scopeMin.min() ?? 0) == 0, "Old scope audio leaked after restart")
let order = Analyzer(); order.setScopeEnabled(true)
let ascending = (0..<(96*200)).map { Float($0 % 96) / 95 - 0.5 }
ascending.withUnsafeBufferPointer { order.consume($0.baseAddress!, frames: ascending.count, channels: 1, sampleRate: rate, testTime: 12) }
precondition(order.latest().scopeHighFirst.allSatisfy { !$0 }, "Scope extrema order is wrong for ascending samples")
let descending = ascending.map { -$0 }
descending.withUnsafeBufferPointer { order.consume($0.baseAddress!, frames: descending.count, channels: 1, sampleRate: rate, testTime: 13) }
precondition(order.latest().scopeHighFirst.allSatisfy { $0 }, "Scope extrema order is wrong for descending samples")
print("Stereo, planar buffers, mono fallback and in-memory scope passed")
