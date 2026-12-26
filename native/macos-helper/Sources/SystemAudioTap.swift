import Foundation
import CoreAudio
import AudioToolbox
import AVFoundation

/// Captures everything the Mac is playing as 16 kHz mono Float32 audio,
/// the format Whisper expects.
///
/// How the audio flows:
///   process tap -> aggregate device -> callback -> converter -> onAudio
@available(macOS 14.2, *)
final class SystemAudioTap {
    // Core Audio refers to objects by number. "Unknown" means "not created yet".
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?

    /// Runs the audio callback. Keep work here short.
    private let ioQueue = DispatchQueue(label: "com.screenlens.audio.io")
    /// Delivers converted audio, so slow output can't delay the callback.
    private let writeQueue = DispatchQueue(label: "com.screenlens.audio.write")

    // MARK: - Start

    /// Starts capturing. `onAudio` is called repeatedly with small chunks.
    func start(onAudio: @escaping (Data) -> Void) throws {
        // `defer` runs when this function exits, including when it throws.
        var started = false
        defer { if !started { stop() } }

        // 1. Create a tap on all processes. The empty list means "exclude nobody".
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.isPrivate = true            // hidden from other apps
        description.muteBehavior = .unmuted     // you still hear the sound
        try check(AudioHardwareCreateProcessTap(description, &tapID), "create tap")

        // 2. Ask the tap which format it produces (often 48 kHz).
        var tapFormat = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var address = propertyAddress(kAudioTapPropertyFormat)
        try check(
            AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &tapFormat),
            "read tap format")
        log("Tap: \(tapFormat.mSampleRate) Hz, \(tapFormat.mChannelsPerFrame) channel(s)")

        // 3. Prepare the converter from the tap's format to Whisper's format.
        guard let inputFormat = AVAudioFormat(streamDescription: &tapFormat),
              let outputFormat = AVAudioFormat(
                  commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                  channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inputFormat, to: outputFormat)
        else {
            throw makeError("create converter", code: -1)
        }

        // 4. A tap can't be read directly. Wrap it in a virtual "aggregate"
        //    device, with the real output device providing the timing clock.
        let outputUID = try defaultOutputUID()
        let settings: [String: Any] = [
            kAudioAggregateDeviceNameKey: "ScreenLens Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [
                [kAudioSubDeviceUIDKey: outputUID]
            ],
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: true,  // keeps clocks in sync
                ]
            ],
        ]
        try check(
            AudioHardwareCreateAggregateDevice(settings as CFDictionary, &deviceID),
            "create aggregate device")

        // 5. Register the callback Core Audio runs whenever new audio is ready.
        let status = AudioDeviceCreateIOProcIDWithBlock(&ioProcID, deviceID, ioQueue) {
            [writeQueue] _, inputData, _, _, _ in
            // "NoCopy" borrows Core Audio's memory, which is only valid inside
            // this callback. `convert` returns its own copy, so that's safe to keep.
            guard let buffer = AVAudioPCMBuffer(
                      pcmFormat: inputFormat, bufferListNoCopy: inputData, deallocator: nil),
                  let data = Self.convert(buffer, using: converter)
            else { return }
            writeQueue.async { onAudio(data) }
        }
        try check(status, "create callback")

        // 6. Start the audio flowing.
        try check(AudioDeviceStart(deviceID, ioProcID), "start device")
        started = true
    }

    // MARK: - Stop

    /// Stops capture and removes everything `start` created, in reverse order.
    /// Safe to call twice. Don't call it from inside `onAudio`: it would deadlock.
    func stop() {
        if let ioProcID {
            AudioDeviceStop(deviceID, ioProcID)
            AudioDeviceDestroyIOProcID(deviceID, ioProcID)
            self.ioProcID = nil
        }
        if deviceID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyAggregateDevice(deviceID)
            deviceID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
        // An empty `sync` waits until earlier work on that queue has finished.
        ioQueue.sync {}
        writeQueue.sync {}
    }

    // MARK: - Conversion

    /// Resamples one chunk. Returns nil if there is nothing to send.
    private static func convert(
        _ input: AVAudioPCMBuffer, using converter: AVAudioConverter
    ) -> Data? {
        guard input.frameLength > 0 else { return nil }

        // Fewer samples per second out means a smaller buffer.
        // The extra 32 leaves room for samples held over from the last chunk.
        let ratio = converter.outputFormat.sampleRate / input.format.sampleRate
        let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 32
        guard let output = AVAudioPCMBuffer(
            pcmFormat: converter.outputFormat, frameCapacity: capacity)
        else { return nil }

        // The converter asks for input until we say there's none left.
        // `.noDataNow` means "more later"; `.endOfStream` would finish it for good.
        var supplied = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if supplied {
                inputStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            inputStatus.pointee = .haveData
            return input
        }

        guard status != .error, output.frameLength > 0,
              let samples = output.floatChannelData?[0]   // channel 0 = our mono channel
        else { return nil }
        return Data(bytes: samples,
                    count: Int(output.frameLength) * MemoryLayout<Float>.size)
    }

    // MARK: - Core Audio helpers

    /// Finds the unique ID of the speakers or headphones currently in use.
    private func defaultOutputUID() throws -> String {
        var outputID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = propertyAddress(kAudioHardwarePropertyDefaultOutputDevice)
        try check(
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &outputID),
            "find output device")

        // `Unmanaged` = a C object whose memory Swift doesn't track yet.
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        address = propertyAddress(kAudioDevicePropertyDeviceUID)
        try check(
            AudioObjectGetPropertyData(outputID, &address, 0, nil, &size, &uid),
            "read output device UID")
        guard let uid else { throw makeError("read output device UID", code: -1) }
        return uid.takeRetainedValue() as String   // Swift now manages the memory
    }

    /// Core Audio properties are looked up by "address": which one, and where.
    private func propertyAddress(
        _ selector: AudioObjectPropertySelector
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
    }

    /// Turns a C-style status code into a Swift error that names the failed step.
    private func check(_ status: OSStatus, _ step: String) throws {
        if status != noErr { throw makeError(step, code: Int(status)) }
    }

    private func makeError(_ step: String, code: Int) -> NSError {
        NSError(domain: NSOSStatusErrorDomain, code: code,
                userInfo: [NSLocalizedDescriptionKey: "Failed to \(step)"])
    }
}