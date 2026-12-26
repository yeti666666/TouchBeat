import Foundation
import Accelerate

struct Metrics {
    var level: Float = 0
    var bass: Float = 0
    var kick: Float = 0
    var dynamicKick: Float = 0
    var bands: [Float] = []
    var leftRMS: Float = 0
    var rightRMS: Float = 0
    var stereoAvailable = false
    // Only a short, in-memory min/max envelope; never written to disk.
    var scopeMin: [Float] = []
    var scopeMax: [Float] = []
    var scopeHighFirst: [Bool] = []
    var timestamp: TimeInterval = 0
    func pulse(mode: String, bassBoost: Float) -> Float {
        switch mode {
        case "dynamic": return dynamicKick
        default: return kick * bassBoost
        }
    }
}

private final class ScopeAccumulator {
    let count = 128
    var minimum = [Float](repeating: 0, count: 128)
    var maximum = [Float](repeating: 0, count: 128)
    var highFirst = [Bool](repeating: false, count: 128)
    var index = 0, samples = 0, lowPosition = 0, highPosition = 0
    var low: Float = 0, high: Float = 0
    var nextPublish: TimeInterval = 0
    @inline(__always) func append(_ value: Float, stride: Int) {
        if samples == 0 {
            low = value; high = value; lowPosition = 0; highPosition = 0
        } else {
            if value < low { low = value; lowPosition = samples }
            if value > high { high = value; highPosition = samples }
        }
        samples += 1
        if samples >= stride {
            minimum[index] = low; maximum[index] = high; highFirst[index] = highPosition < lowPosition
            index = (index + 1) % count; samples = 0
        }
    }
}

final class Analyzer {
    private let lock = NSLock()
    private var metrics = Metrics()
    private let n = 2048
    private let fft: FFTSetup
    private var samples = [Float](repeating: 0, count: 2048)
    private var fill = 0
    private var window = [Float](repeating: 0, count: 2048)
    private var weighted = [Float](repeating: 0, count: 2048)
    private var real = [Float](repeating: 0, count: 1024)
    private var imag = [Float](repeating: 0, count: 1024)
    private var low40: Float = 0
    private var low160: Float = 0
    private var low160b: Float = 0
    private var low160c: Float = 0
    private var dynamicEnvelope: Float = 0
    private var lastDynamic: TimeInterval = 0
    private var fastBass: Float = 0
    private var spectralBass: Float = 0
    private var slowBass: Float = 0
    private var lastKick: TimeInterval = 0
    private var kickEnvelope: Float = 0
    private var previousTime: TimeInterval = 0
    // Guarded by `lock`. The active accumulator is only mutated on the audio callback.
    private var scope: ScopeAccumulator?
    let bandCount = 32
    private var bandEdges = [Int](repeating: 0, count: 33)
    private var bandRate: Double = 0
    private var rawBands = [Float](repeating: 0, count: 32)
    private var bandFast = [Float](repeating: 0, count: 32)
    private var bandSlow = [Float](repeating: 0, count: 32)
    private var bandLevels = [Float](repeating: 0, count: 32)
    private var globalSlow: Float = 0
    init() {
        fft = vDSP_create_fftsetup(11, FFTRadix(kFFTRadix2))!
        vDSP_hann_window(&window, vDSP_Length(n), Int32(vDSP_HANN_NORM))
    }
    deinit { vDSP_destroy_fftsetup(fft) }
    func latest() -> Metrics { lock.lock(); defer { lock.unlock() }; return metrics }
    func setScopeEnabled(_ enabled: Bool) {
        lock.lock(); defer { lock.unlock() }
        if enabled {
            if scope == nil { scope = ScopeAccumulator() }
        } else if scope != nil {
            scope = nil
            metrics.scopeMin = []; metrics.scopeMax = []; metrics.scopeHighFirst = []
        }
    }
    // Input is interleaved or mono Float32 PCM. Called on a single audio callback queue.
    func consume(_ data: UnsafePointer<Float>, frames: Int, channels: Int, sampleRate: Double, testTime: TimeInterval? = nil, planarRight: UnsafePointer<Float>? = nil) {
        guard frames > 0, channels > 0, sampleRate > 0 else { return }
        lock.lock()
        let activeScope = scope
        lock.unlock()
        if bandRate != sampleRate {
            bandRate = sampleRate
            let fMin = 40.0, fMax = 12000.0
            for i in 0...bandCount {
                let f = fMin * pow(fMax / fMin, Double(i) / Double(bandCount))
                let bin = min(n/2 - 1, max(1, Int(round(f * Double(n) / sampleRate))))
                bandEdges[i] = i == 0 ? bin : max(bandEdges[i-1] + 1, bin)
            }
        }
        var sum: Float = 0
        var leftSum: Float = 0
        var rightSum: Float = 0
        let hasStereo = planarRight != nil || channels > 1
        let scopeStride = max(1, Int(sampleRate / 500))
        var bassSum: Float = 0
        var midSum: Float = 0
        let alpha40 = Float(1 - exp(-2 * Double.pi * 40 / sampleRate))
        let alpha160 = Float(1 - exp(-2 * Double.pi * 160 / sampleRate))
        for frame in 0..<frames {
            let left = data[frame * channels]
            let right = planarRight?[frame] ?? (channels > 1 ? data[frame * channels + 1] : left)
            var mono: Float = 0
            if planarRight != nil {
                mono = (left + right) * 0.5
            } else {
                for c in 0..<channels { mono += data[frame * channels + c] }
                mono /= Float(channels)
            }
            leftSum += left * left
            rightSum += right * right
            sum += mono * mono
            activeScope?.append(mono, stride: scopeStride)
            low160 += alpha160 * (mono - low160)
            low160b += alpha160 * (low160 - low160b)
            low160c += alpha160 * (low160b - low160c)
            low40 += alpha40 * (low160c - low40)
            let band = low160c - low40
            bassSum += band * band
            let mid = mono - low160c
            midSum += mid * mid
            samples[fill] = mono
            fill += 1
            if fill == n {
                analyzeFFT(rate: sampleRate)
                for i in 0..<(n/2) { samples[i] = samples[i+n/2] }
                fill = n/2
            }
        }
        let rms = sqrt(sum / Float(frames))
        let now = testTime ?? ProcessInfo.processInfo.systemUptime
        let dt = previousTime == 0 ? 0.01 : min(0.2, Float(now - previousTime))
        previousTime = now
        kickEnvelope *= exp(-dt / 0.075)
        dynamicEnvelope *= exp(-dt / 0.065)
        let bandRMS = sqrt(bassSum / Float(frames))
        let midRMS = sqrt(midSum / Float(frames))
        let previousFast = fastBass
        fastBass += (bandRMS - fastBass) * 0.5
        slowBass += (fastBass - slowBass) * min(1, dt / 0.30)
        let rise = fastBass - previousFast
        let lowDominance = bandRMS / max(0.0001, midRMS)
        // Dynamic beat: 40-160 Hz onset relative to its own slow baseline.
        // Mid/high frequencies only gate dominance, never trigger the beat.
        // A steep low-band attack passes even under a loud steady mid/high bed.
        let standard = bandRMS > rms * 0.12 && lowDominance > 0.30 && bandRMS > slowBass * 1.22 && rise > max(0.00025, slowBass * 0.18)
        let strongAttack = rise > max(0.0008, slowBass * 0.50) && bandRMS > slowBass * 1.30
        if (standard || strongAttack) && fastBass > 0.0008 && slowBass > 0.0005 && now - lastDynamic > 0.16 {
            let bassImpact = rise / max(0.0008, slowBass * 0.20)
            dynamicEnvelope = max(dynamicEnvelope, min(1, bassImpact * 1.35))
            lastDynamic = now
        }
        if bandRMS > rms * 0.22 && rise > rms * 0.065 && fastBass > 0.0015 && fastBass > slowBass * 1.2 && rise > max(0.0005, slowBass * 0.12) && now - lastKick > 0.16 {
            kickEnvelope = max(kickEnvelope, min(1, rise / max(0.002, slowBass * 0.3)))
            lastKick = now
        }
        globalSlow += (rawBands.reduce(0, +) - globalSlow) * min(1, dt / 0.60)
        let ref = max(0.0008, globalSlow * 0.04)
        for i in 0..<bandCount {
            let raw = rawBands[i]
            let isLow = i < 10
            let alpha: Float = isLow ? 0.68 : 0.45
            bandFast[i] += (raw - bandFast[i]) * alpha
            bandSlow[i] += (bandFast[i] - bandSlow[i]) * min(1, dt / 0.60)
            let gain: Float = isLow ? 1.0 : (i < 22 ? 1.08 : 1.15)
            let floor = bandSlow[i] * 0.15
            let scale = max(ref, bandSlow[i] * 2.2)
            var v = (bandFast[i] - floor) / scale * gain
            if i < 8 { v += dynamicEnvelope * 0.35 * (1 - Float(i) / 8) }
            bandLevels[i] = min(1, max(0, v))
        }
        lock.lock()
        metrics.level = rms; metrics.bass = fastBass * 1.6 + spectralBass * 0.15; metrics.kick = kickEnvelope; metrics.dynamicKick = dynamicEnvelope; metrics.bands = bandLevels
        metrics.leftRMS = sqrt(leftSum / Float(frames)); metrics.rightRMS = sqrt(rightSum / Float(frames)); metrics.stereoAvailable = hasStereo
        if let activeScope = activeScope, scope === activeScope && now >= activeScope.nextPublish {
            if activeScope.nextPublish == 0 || now - activeScope.nextPublish > 0.1 { activeScope.nextPublish = now }
            activeScope.nextPublish += 1.0 / 60.0
            let i = activeScope.index
            metrics.scopeMin = Array(activeScope.minimum[i...]) + Array(activeScope.minimum[..<i])
            metrics.scopeMax = Array(activeScope.maximum[i...]) + Array(activeScope.maximum[..<i])
            metrics.scopeHighFirst = Array(activeScope.highFirst[i...]) + Array(activeScope.highFirst[..<i])
        }
        metrics.timestamp = now
        lock.unlock()
    }
    private func analyzeFFT(rate: Double) {
        vDSP_vmul(samples, 1, window, 1, &weighted, 1, vDSP_Length(n))
        real.withUnsafeMutableBufferPointer { rp in
            imag.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                weighted.withUnsafeBufferPointer { wp in
                    wp.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: n/2) { p in
                        vDSP_ctoz(p, 2, &split, 1, vDSP_Length(n/2))
                    }
                }
                vDSP_fft_zrip(fft, &split, 1, 11, FFTDirection(FFT_FORWARD))
            }
        }
        let low = max(1, Int(ceil(40 * Double(n) / rate)))
        let high = min(n/2-1, Int(floor(160 * Double(n) / rate)))
        var power: Float = 0
        if low <= high { for i in low...high { power += real[i]*real[i] + imag[i]*imag[i] } }
        let bass = sqrt(power) / Float(n)
        spectralBass = bass
        for i in 0..<bandCount {
            let lo = bandEdges[i], hi = max(lo, bandEdges[i+1] - 1)
            var p: Float = 0
            if lo <= hi { for k in lo...hi { p += real[k]*real[k] + imag[k]*imag[k] } }
            rawBands[i] = sqrt(p) / Float(n) * 2
        }
    }
}

final class Meter {
    var value: Float = 0
    var peak: Float = 0
    private var peakUntil: TimeInterval = 0
    private var adaptive: Float = 0.06
    func update(metrics: Metrics, now: TimeInterval, dt: Float, sensitivity: Float, bassBoost: Float, release: Float, noiseGate: Float = 0.0012, beatMode: String = "bass") {
        let fresh = now - metrics.timestamp < 0.25
        let rms = fresh ? metrics.level : 0
        let bass = fresh ? metrics.bass : 0
        let beat = fresh ? metrics.pulse(mode: beatMode, bassBoost: bassBoost) : 0
        let gate = noiseGate
        let dynamic = beatMode == "dynamic"
        let bassWeight: Float = dynamic ? 0.22 : 0.30
        let beatWeight: Float = dynamic ? 0.46 : 0.38
        let effectiveRelease: Float = dynamic ? release * 0.65 : release
        let signal = rms > gate ? max(0, rms - gate) + bass * bassBoost * bassWeight : 0
        if signal > gate {
            let adaptRate: Float = signal > adaptive ? 0.002 : 0.00008
            adaptive += (signal - adaptive) * adaptRate
            adaptive = min(0.25, max(0.012, adaptive))
        }
        let normalized = min(1, signal * sensitivity / max(0.07, adaptive * 3.6))
        var target = pow(normalized, 0.70) * 0.49
        if signal > gate { target = min(1, target + beat * beatWeight) }
        let tau: Float = target > value ? 0.012 : effectiveRelease
        value += (target - value) * (1 - exp(-dt / max(0.01, tau)))
        if target == 0 && value < 0.012 { value = 0 }
        if value >= peak { peak = value; peakUntil = now + 0.2 }
        else if now > peakUntil { peak = max(value, peak - dt * 1.4) }
        if value == 0 && peak < 0.012 { peak = 0 }
    }
}
