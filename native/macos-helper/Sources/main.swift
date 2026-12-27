import Foundation

/// Tells C# we're connected and which protocol version we speak.
/// This must always be the first frame.
func sendHello() throws {
    try writeFrame(type: .json, payload: Data(#"{"type":"hello","protocol":1}"#.utf8))
}

/// Sends a 10-second beep. This tests the frames and the .wav file
/// without needing Core Audio or any permission.
func runTone() throws {
    let sampleRate = 16_000.0
    let frequency = 440.0          // the musical note A
    let samplesPerChunk = 1_600    // 0.1 seconds

    for chunk in 0..<100 {
        var samples: [Float] = []
        for i in 0..<samplesPerChunk {
            // Keep counting across chunks, so the wave has no gaps or clicks.
            let time = Double(chunk * samplesPerChunk + i) / sampleRate
            let wave = sin(2.0 * Double.pi * frequency * time)
            samples.append(Float(0.2 * wave))    // 0.2 = 20% volume
        }
        // View the array's memory as raw bytes and copy it into a Data.
        let payload = samples.withUnsafeBytes { Data($0) }
        try writeFrame(type: .pcm, payload: payload)
    }
}

/// Streams system audio until C# stops us, or for 60 seconds at most.
///
/// `@available` promises the compiler this only runs on macOS 14.2 or later,
/// so `SystemAudioTap` can be used inside it.
@available(macOS 14.2, *)
func runCapture() throws {
    let tap = SystemAudioTap()
    try tap.start { data in
        do {
            try writeFrame(type: .pcm, payload: data)
        } catch {
            log("Could not send audio: \(error)")   // C# has probably closed
            exit(1)
        }
    }

    Thread.sleep(forTimeInterval: 60)   // audio arrives on other threads meanwhile
    tap.stop()
}

// The program starts here. arguments[0] is the program itself, so [1] is the mode.
let mode = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "capture"

do {
    try sendHello()

    switch mode {
    case "hello":
        break                       // the hello frame is the whole test
    case "tone":
        try runTone()
    case "capture":
        if #available(macOS 14.2, *) {
            try runCapture()
        } else {
            log("Audio capture needs macOS 14.2 or later")
            exit(1)
        }
    default:
        log("Unknown mode '\(mode)'. Use hello, tone or capture.")
        exit(1)
    }
} catch {
    log("Helper failed: \(error)")
    exit(1)
}