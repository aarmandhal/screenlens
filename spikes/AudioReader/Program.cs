using System.Buffers.Binary;            // BinaryPrimitives: bytes -> numbers
using System.Diagnostics;               // Process: start other programs
using System.Runtime.InteropServices;   // MemoryMarshal: view bytes as floats
using System.Text.Json;                 // JsonDocument: read JSON

/// <summary>The kind of data in a frame. Must match FrameType in FrameWriter.swift.</summary>
enum FrameType : byte
{
    Json = 1,   // text messages, such as "hello"
    Png = 2,    // screen captures
    Pcm = 3     // raw audio samples
}

/// <summary>One message from the helper.</summary>
// A "record" is a short way to write a class that just holds data.
record Frame(FrameType Type, byte[] Payload);

/// <summary>
/// Starts the Swift helper, reads 10 seconds of audio from it and saves out.wav.
/// Usage: AudioReader path/to/slhelper [hello|tone|capture]
/// </summary>
static class Program
{
    const int SampleRate = 16_000;                               // samples per second
    const int BytesPerSample = 4;                                // one 32-bit float
    const int TargetBytes = 10 * SampleRate * BytesPerSample;    // 10 seconds = 640,000
    const int MaxFrameBytes = 10_000_000;                        // anything bigger is a bug

    // Main's return value is the exit code: 0 = success, anything else = failure.
    static int Main(string[] args)
    {
        if (args.Length is < 1 or > 2)
        {
            Console.WriteLine("Usage: AudioReader <path to slhelper> [hello|tone|capture]");
            return 1;
        }

        string mode = args.Length == 2 ? args[1] : "capture";

        // "using" cleans the object up automatically when Main ends.
        using Process helper = StartHelper(args[0], mode);
        using MemoryStream audio = new();   // a byte array that grows as we write

        // BaseStream gives raw bytes. StandardOutput itself would decode them as text.
        Stream input = helper.StandardOutput.BaseStream;

        try
        {
            while (audio.Length < TargetBytes)
            {
                Frame frame = ReadFrame(input);
                switch (frame.Type)
                {
                    case FrameType.Json:
                        CheckHello(frame.Payload);
                        break;
                    case FrameType.Pcm:
                        audio.Write(frame.Payload);
                        break;
                }
            }
        }
        catch (EndOfStreamException)
        {
            // The helper closed its output before sending 10 seconds.
            Console.WriteLine($"Helper stopped early after {audio.Length} bytes of audio");
            return 1;
        }
        finally
        {
            // Runs on success and on failure, so the helper never keeps running.
            if (!helper.HasExited)
            {
                helper.Kill();
            }
        }

        // The last frame may overshoot, so keep exactly 10 seconds. [..n] = first n items.
        byte[] samples = audio.ToArray()[..TargetBytes];

        // 0 means pure silence: usually a missing permission, or nothing was playing.
        Console.WriteLine($"Peak volume: {Peak(samples):F3}");
        WriteWav("out.wav", samples);
        Console.WriteLine($"Saved {Path.GetFullPath("out.wav")}");
        return 0;
    }

    /// <summary>Starts the helper with its output connected to this program.</summary>
    static Process StartHelper(string path, string mode)
    {
        // The braces set properties on the new object as it is created.
        ProcessStartInfo info = new(Path.GetFullPath(path))
        {
            RedirectStandardOutput = true,   // frames arrive here
            RedirectStandardError = true,    // log lines arrive here
            UseShellExecute = false          // required for redirecting
        };
        info.ArgumentList.Add(mode);

        // "??" means: if the left side is null, do the right side instead.
        Process process = Process.Start(info)
            ?? throw new InvalidOperationException("Could not start the helper");

        // Print the helper's log lines as they arrive. If nobody read stderr,
        // it could fill up and freeze the helper.
        process.ErrorDataReceived += (_, e) =>
        {
            if (e.Data is not null)
            {
                Console.Error.WriteLine($"[helper] {e.Data}");
            }
        };
        process.BeginErrorReadLine();
        return process;
    }

    /// <summary>Reads one frame: [1 byte type][4 bytes length][payload].</summary>
    /// <exception cref="EndOfStreamException">The helper closed its output.</exception>
    static Frame ReadFrame(Stream input)
    {
        // ReadExactly waits for all 5 bytes. Plain Read may return fewer.
        byte[] header = new byte[5];
        input.ReadExactly(header);

        FrameType type = (FrameType)header[0];
        // AsSpan(1) skips the type byte. UInt32 = 4 bytes, matching the Swift side.
        uint length = BinaryPrimitives.ReadUInt32LittleEndian(header.AsSpan(1));

        // A bad header means we lost our place in the stream, so stop here.
        if (!Enum.IsDefined(type) || length > MaxFrameBytes)
        {
            throw new InvalidDataException($"Bad frame: type {header[0]}, length {length}");
        }

        byte[] payload = new byte[length];
        input.ReadExactly(payload);
        return new Frame(type, payload);
    }

    /// <summary>Checks that the helper speaks the same protocol version as us.</summary>
    static void CheckHello(byte[] payload)
    {
        using JsonDocument doc = JsonDocument.Parse(payload);
        int protocol = doc.RootElement.GetProperty("protocol").GetInt32();
        if (protocol != 1)
        {
            throw new InvalidDataException($"Unsupported protocol {protocol}");
        }

        Console.WriteLine($"Connected, protocol {protocol}");
    }

    /// <summary>Finds the loudest sample: 0 is silence, 1 is full volume.</summary>
    static float Peak(byte[] audio)
    {
        float peak = 0;
        // Cast treats every 4 bytes as one float, without copying anything.
        foreach (float sample in MemoryMarshal.Cast<byte, float>(audio))
        {
            peak = MathF.Max(peak, MathF.Abs(sample));   // samples can be negative
        }

        return peak;
    }

    /// <summary>Saves mono 32-bit float audio as a .wav file.</summary>
    static void WriteWav(string path, byte[] audio)
    {
        using BinaryWriter writer = new(File.Create(path));

        // The type decides the size: int = 4 bytes, short = 2 bytes.
        // "..."u8 writes plain bytes. A normal string would get a length added in front.

        // File header
        writer.Write("RIFF"u8);
        writer.Write(36 + audio.Length);                // bytes after this field
        writer.Write("WAVE"u8);

        // Format block: how to interpret the audio
        writer.Write("fmt "u8);                         // the trailing space is required
        writer.Write(16);                               // size of this block
        writer.Write((short)3);                         // 3 = float samples
        writer.Write((short)1);                         // channels: mono
        writer.Write(SampleRate);
        writer.Write(SampleRate * BytesPerSample);      // bytes per second
        writer.Write((short)BytesPerSample);            // bytes per sample, all channels
        writer.Write((short)(BytesPerSample * 8));      // bits per sample

        // Data block: the audio itself
        writer.Write("data"u8);
        writer.Write(audio.Length);
        writer.Write(audio);
    }
}