import Foundation

// Uint8 enum for type safety
enum FrameType: UInt8 {
    case json = 1   // text messages, such as "hello"
    case png = 2    // screen captures (used later)
    case pcm = 3    // raw audio samples
}

// Error enum for Frame operations
enum FrameError : Error {
    case payloadTooLarge

}

/// Builds one frame in memory: [1 byte type][4 bytes length][payload].
///
/// The length tells the reader where each frame ends. A separator character
/// wouldn't work, because audio data can contain any byte value.
func makeFrame(type: FrameType, payload: Data) throws -> Data {
    // The length field is 4 bytes, so it can't describe more than UInt32.max.
    guard payload.count <= UInt32.max else {
        throw FrameError.payloadTooLarge
    }

    var frame = Data(capacity: 5 + payload.count)   // reserve space up front
    frame.append(type.rawValue)

    // Little-endian = smallest byte first. C# uses ReadUInt32LittleEndian.
    let length = UInt32(payload.count).littleEndian
    withUnsafeBytes(of: length) { lengthBytes in
        frame.append(contentsOf: lengthBytes)       // the number's 4 raw bytes
    }

    frame.append(payload)
    return frame
}

/// Builds a frame and sends it to stdout, where the C# app reads it.
func writeFrame(type: FrameType, payload: Data) throws {
    let frame = try makeFrame(type: type, payload: payload)
    try FileHandle.standardOutput.write(contentsOf: frame)
}

/// Writes a log line to stderr.
///
/// Never use plain `print()` in this program: it writes to stdout and would
/// corrupt the frames.
func log(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}