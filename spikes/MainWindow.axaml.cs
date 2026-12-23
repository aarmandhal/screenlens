using System;
using System.Threading.Tasks;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Threading;

namespace spikes;

public partial class MainWindow : Window
{
    private bool _clickThrough;   // fields start as false

    public MainWindow()
    {
        InitializeComponent();
    }

    protected override void OnOpened(EventArgs e)
    {
        base.OnOpened(e);         // still run the parent's version

        Console.WriteLine("Drag the window, then press Enter here to toggle click-through.");

        // Wait for Enter on a background thread, so the window doesn't freeze.
        Task.Run(() =>
        {
            while (Console.ReadLine() is not null)
            {
                // Only the UI thread may touch the window, so hand the work back to it.
                Dispatcher.UIThread.Post(() =>
                {
                    _clickThrough = !_clickThrough;   // ! flips true/false
                    ClickThrough.Set(this, _clickThrough);
                    Console.WriteLine($"Click-through: {_clickThrough}"); // $ inserts values
                });
            }
        });
    }

    // Lets you drag a window that has no title bar.
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);

        if (e.GetCurrentPoint(this).Properties.IsLeftButtonPressed)
            BeginMoveDrag(e);
    }
}