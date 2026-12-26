import Foundation

/// Sends the hello message, then streams system audio for 15 seconds.
///
/// `@available` promises the compiler this only runs on macOS 14.2 or later,
/// so `SystemAudioTap` can be used inside it.
@available(macOS 14.2, *)
func runCapture() throws {
    // Say hello first, so C# can check that both sides use the same protocol.
    try writeFrame(type: .json, payload: Data(#"{"type":"hello","protocol":1}"#.utf8))

    let tap = SystemAudioTap()
    try tap.start { data in
        do {
            try writeFrame(type: .pcm, payload: data)
        } catch {
            log("Could not send audio: \(error)")   // C# has probably closed
            exit(1)
        }
    }

    Thread.sleep(forTimeInterval: 15)   // audio arrives on other threads meanwhile
    tap.stop()
}

// The program starts here. `if #available` checks the macOS version at runtime.
if #available(macOS 14.2, *) {
    do {
        try runCapture()
    } catch {
        log("Capture failed: \(error)")
        exit(1)
    }
} else {
    log("ScreenLens audio capture needs macOS 14.2 or later")
    exit(1)
}