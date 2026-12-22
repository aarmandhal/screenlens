using Avalonia.Controls;
using System;

namespace spikes;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
    }

    protected override void OnOpened(EventArgs e)
    {
        base.OnOpened(e);
        ClickThrough.Apply(this);
    }
}