import Foundation
import CoreAudio
import AudioToolbox
import AVFoundation

struct InputDevice { let id: AudioDeviceID; let uid: String; let name: String }

func inputDevices() -> [InputDevice] {
    var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &ids) == noErr else { return [] }
    func string(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector) -> String? {
        var p = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var value: CFString = "" as CFString
        var bytes = UInt32(MemoryLayout<CFString>.size)
        return AudioObjectGetPropertyData(id, &p, 0, nil, &bytes, &value) == noErr ? (value as String) : nil
    }
    return ids.compactMap { id in
        var p = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration, mScope: kAudioDevicePropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
        var bytes: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &p, 0, nil, &bytes) == noErr, bytes > 0 else { return nil }
        let memory = UnsafeMutableRawPointer.allocate(byteCount: Int(bytes), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { memory.deallocate() }
        guard AudioObjectGetPropertyData(id, &p, 0, nil, &bytes, memory) == noErr else { return nil }
        let list = UnsafeMutableAudioBufferListPointer(memory.assumingMemoryBound(to: AudioBufferList.self))
        guard list.reduce(0, { $0 + Int($1.mNumberChannels) }) > 0, let uid = string(id, kAudioDevicePropertyDeviceUID), let name = string(id, kAudioObjectPropertyName) else { return nil }
        return InputDevice(id: id, uid: uid, name: name)
    }
}

final class Capture {
    let analyzer = Analyzer()
    var onError: ((String) -> Void)?
    private var tap: AudioObjectID = 0
    private var aggregate: AudioObjectID = 0
    private var io: AudioDeviceIOProcID?
    private var engine: AVAudioEngine?
    private var generation = 0
    func stop() {
        generation += 1
        if let e = engine { e.inputNode.removeTap(onBus: 0); e.stop(); engine = nil }
        if let p = io { AudioDeviceStop(aggregate, p); AudioDeviceDestroyIOProcID(aggregate, p); io = nil }
        if aggregate != 0 { AudioHardwareDestroyAggregateDevice(aggregate); aggregate = 0 }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap); tap = 0 }
    }
    func system() {
        stop()
        let d = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        d.name = "TouchBeat 系统音频"
        d.isPrivate = true
        d.muteBehavior = .unmuted
        var result = AudioHardwareCreateProcessTap(d, &tap)
        guard result == noErr else { onError?("无法创建系统音频采集（\(result)）"); stop(); return }
        var format = AudioStreamBasicDescription()
        var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        result = AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &format)
        guard result == noErr, format.mFormatID == kAudioFormatLinearPCM, (format.mFormatFlags & kAudioFormatFlagIsFloat) != 0, format.mBitsPerChannel == 32 else { onError?("当前系统音频格式不受支持（\(result)）"); stop(); return }
        let config: [String: Any] = [kAudioAggregateDeviceNameKey: "TouchBeat 私有采集", kAudioAggregateDeviceUIDKey: UUID().uuidString, kAudioAggregateDeviceIsPrivateKey: true, kAudioAggregateDeviceTapAutoStartKey: true, kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: d.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]]
        result = AudioHardwareCreateAggregateDevice(config as CFDictionary, &aggregate)
        guard result == noErr else { onError?("无法创建系统采集通道（\(result)）"); stop(); return }
        let analyzer = self.analyzer
        result = AudioDeviceCreateIOProcIDWithBlock(&io, aggregate, nil) { _, input, _, _, _ in
            let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
            guard let buffer = list.first, let data = buffer.mData else { return }
            let channels = max(1, Int(buffer.mNumberChannels))
            var frames = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / channels
            let right: UnsafePointer<Float>?
            if channels == 1 && list.count > 1, let rightData = list[1].mData, list[1].mNumberChannels == 1 {
                frames = min(frames, Int(list[1].mDataByteSize) / MemoryLayout<Float>.size)
                right = UnsafePointer(rightData.assumingMemoryBound(to: Float.self))
            } else { right = nil }
            analyzer.consume(data.assumingMemoryBound(to: Float.self), frames: frames, channels: channels, sampleRate: format.mSampleRate, planarRight: right)
        }
        guard result == noErr, let io = io else { onError?("无法创建音频回调（\(result)）"); stop(); return }
        result = AudioDeviceStart(aggregate, io)
        if result != noErr { onError?("无法启动系统音频（\(result)）"); stop() }
    }
    func microphone(uid: String) {
        stop()
        let requestGeneration = generation
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                DispatchQueue.main.async { guard self.generation == requestGeneration else { return }; if allowed { self.startMic(uid: uid) } else { self.onError?("麦克风权限未开启，请在系统设置中允许 TouchBeat 使用麦克风。") } }
            }
            return
        }
        startMic(uid: uid)
    }
    private func startMic(uid: String) {
        let devices = inputDevices()
        guard let device = devices.first(where: { $0.uid == uid }) else { onError?("所选输入设备不可用，请重新选择。"); return }
        let e = AVAudioEngine()
        let input = e.inputNode
        guard let unit = input.audioUnit else { onError?("无法打开音频输入设备。"); return }
        var id = device.id
        let result = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &id, UInt32(MemoryLayout<AudioDeviceID>.size))
        guard result == noErr else { onError?("无法切换输入设备（\(result)）"); return }
        let requestGeneration = generation
        // Switching the Audio Unit's device posts an asynchronous engine configuration change.
        // Wait for it to settle before installing the tap, otherwise AVAudioEngine can discard it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self = self, self.generation == requestGeneration else { return }
            let format = input.inputFormat(forBus: 0)
            guard format.channelCount > 0, format.sampleRate > 0 else { self.onError?("输入设备没有可用音频通道。"); return }
            let analyzer = self.analyzer
            do {
                if #available(macOS 27, *) {
                    try input.installAudioTap(onBus: 0, bufferSize: 512, format: format) { buffer, _ in
                        buffer.withUnsafeAudioBufferList { list in
                            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
                            guard let first = buffers.first, let data = first.mData else { return }
                            let channels = max(1, Int(first.mNumberChannels))
                            var frames = min(buffer.frameLength, Int(first.mDataByteSize) / MemoryLayout<Float>.size / channels)
                            let right: UnsafePointer<Float>?
                            if channels == 1 && buffers.count > 1, let rightData = buffers[1].mData, buffers[1].mNumberChannels == 1 {
                                frames = min(frames, Int(buffers[1].mDataByteSize) / MemoryLayout<Float>.size)
                                right = UnsafePointer(rightData.assumingMemoryBound(to: Float.self))
                            } else { right = nil }
                            analyzer.consume(data.assumingMemoryBound(to: Float.self), frames: frames, channels: channels, sampleRate: buffer.format.sampleRate, planarRight: right)
                        }
                    }
                } else {
                    input.installTap(onBus: 0, bufferSize: 512, format: format) { buffer, _ in
                        guard let channel = buffer.floatChannelData?[0] else { return }
                        let channels = Int(buffer.format.channelCount)
                        if buffer.format.isInterleaved {
                            analyzer.consume(channel, frames: Int(buffer.frameLength), channels: channels, sampleRate: buffer.format.sampleRate)
                        } else {
                            let right = channels > 1 ? UnsafePointer(buffer.floatChannelData![1]) : nil
                            analyzer.consume(channel, frames: Int(buffer.frameLength), channels: 1, sampleRate: buffer.format.sampleRate, planarRight: right)
                        }
                    }
                }
                try e.start(); self.engine = e
            } catch {
                self.onError?("启动麦克风失败：\(error.localizedDescription)")
            }
        }
    }
    deinit { stop() }
}
