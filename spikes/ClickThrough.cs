using System;                          // Console, OperatingSystem
using System.Runtime.InteropServices;  // DllImport: calling native (non-C#) code
using Avalonia.Controls;               // Window

namespace spikes;

/// <summary>
/// Makes a window ignore the mouse, so clicks reach whatever is behind it.
/// </summary>
static class ClickThrough
{
    /// <summary>Turns click-through on or off.</summary>
    /// <param name="window">The Avalonia window to change. It must already be open.</param>
    /// <param name="enabled">true = clicks pass through; false = window is clickable.</param>
    public static void Set(Window window, bool enabled)
    {
        // A "handle" is the operating system's ID for the real window behind Avalonia's.
        var handle = window.TryGetPlatformHandle();

        // "Try..." methods can return null, so check before using the result.
        if (handle is null) return;

        if (OperatingSystem.IsWindows())
            SetWindows(handle.Handle, enabled);
        else if (OperatingSystem.IsMacOS())
            SetMac(handle.Handle, handle.HandleDescriptor, enabled);
    }

    // ---------------- Windows ----------------
    const int GWL_EXSTYLE = -20;          // "give me the extended window style"
    const long WS_EX_TRANSPARENT = 0x20;  // mouse input passes through
    const long WS_EX_LAYERED = 0x80000;   // needed for the flag above to work across apps

    // [DllImport] says: this method's body lives in a native library, not in C#.
    // "extern" means the same, so there are no braces.
    // "nint" is a native-sized integer, used for handles and pointers.
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    static extern nint GetWindowLongPtr(nint hwnd, int index);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    static extern nint SetWindowLongPtr(nint hwnd, int index, nint value);

    static void SetWindows(nint hwnd, bool enabled)
    {
        // The style is a set of on/off bits packed into one number.
        long style = GetWindowLongPtr(hwnd, GWL_EXSTYLE);

        if (enabled)
            style |= WS_EX_LAYERED | WS_EX_TRANSPARENT;  // |= switches bits on
        else
            style &= ~WS_EX_TRANSPARENT;                 // &= ~ switches a bit off

        SetWindowLongPtr(hwnd, GWL_EXSTYLE, (nint)style); // (nint) converts the type
    }

    // ---------------- macOS ----------------

    // Mac windows are Objective-C objects. You call a method on one by "sending a message".
    const string ObjC = "/usr/lib/libobjc.A.dylib";

    // Turns a method name into the ID Objective-C uses (a "selector").
    [DllImport(ObjC)]
    static extern nint sel_registerName(string name);

    // One native function, declared twice with different parameters and return types.
    [DllImport(ObjC, EntryPoint = "objc_msgSend")]
    static extern nint SendPtr(nint receiver, nint selector);

    [DllImport(ObjC, EntryPoint = "objc_msgSend")]
    static extern void SendBool(nint receiver, nint selector,
        [MarshalAs(UnmanagedType.I1)] bool value);        // pass the bool as 1 byte

    // "string?" means the string is allowed to be null.
    static void SetMac(nint handle, string? type, bool enabled)
    {
        // If we were given a view, ask it for the window that contains it.
        var nsWindow = type == "NSView"
            ? SendPtr(handle, sel_registerName("window"))
            : handle;

        // Same as Objective-C: [nsWindow setIgnoresMouseEvents:enabled]
        SendBool(nsWindow, sel_registerName("setIgnoresMouseEvents:"), enabled);
    }
}