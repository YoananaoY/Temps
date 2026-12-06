using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Windows.Forms;
using LibreHardwareMonitor.Hardware;

namespace TempsApp;

internal static class Program
{
[STAThread]
private static void Main()
{
    Application.EnableVisualStyles();
    Application.SetCompatibleTextRenderingDefault(false);

    string openError = "";
    var computer = new Computer
    {
        IsMotherboardEnabled = true,
        IsCpuEnabled = true,
        IsGpuEnabled = true,
        IsMemoryEnabled = true,
        IsStorageEnabled = true
    };

    try
    {
        computer.Open();
    }
    catch (Exception ex)
    {
        computer = null;
        openError = $"{ex.GetType().Name}: {ex.Message}";
    }

    var form = new Form
    {
        Text = "Temperatury",
        FormBorderStyle = FormBorderStyle.None,
        StartPosition = FormStartPosition.Manual,
        Location = new Point(20, 8),
        Size = new Size(1880, 34),
        TopMost = true,
        ShowInTaskbar = false,
        KeyPreview = true,
        BackColor = Color.FromArgb(255, 255, 255),
        Opacity = 0.62
    };

    var path = new GraphicsPath();
    path.AddArc(0, 0, 34, 34, 180, 90);
    path.AddArc(form.Width - 34, 0, 34, 34, 270, 90);
    path.AddArc(form.Width - 34, form.Height - 34, 34, 34, 0, 90);
    path.AddArc(0, form.Height - 34, 34, 34, 90, 90);
    path.CloseAllFigures();
    form.Region = new Region(path);

    var panel = new Panel
    {
        Dock = DockStyle.Fill,
        Padding = new Padding(14, 6, 14, 6),
        BackColor = Color.Transparent
    };
    form.Controls.Add(panel);

    var menu = new ContextMenuStrip();
    var exitItem = menu.Items.Add("Zamknij");
    exitItem.Click += (_, __) => Application.Exit();

    form.ContextMenuStrip = menu;
    panel.ContextMenuStrip = menu;

    var notify = new NotifyIcon
    {
        Icon = form.Icon ?? SystemIcons.Information,
        Visible = true,
        Text = "Temps",
        ContextMenuStrip = menu
    };

    var label = new Label
    {
        Dock = DockStyle.Fill,
        TextAlign = ContentAlignment.MiddleLeft,
        BackColor = Color.Transparent,
        ForeColor = Color.FromArgb(18, 18, 20),
        Font = new Font("Segoe UI", 9.5f, FontStyle.Bold),
        Text = "Ladowanie...",
        ContextMenuStrip = menu
    };
    panel.Controls.Add(label);

    bool dragging = false;
    Point dragOffset = Point.Empty;

    void OnMouseDown(object? sender, MouseEventArgs e)
    {
        if (e.Button == MouseButtons.Left)
        {
            dragging = true;
            dragOffset = new Point(e.X, e.Y);
        }
    }

    void OnMouseMove(object? sender, MouseEventArgs e)
    {
        if (dragging)
        {
            form.Location = new Point(
                form.Left + e.X - dragOffset.X,
                form.Top + e.Y - dragOffset.Y
            );
        }
    }

    void OnMouseUp(object? sender, MouseEventArgs e)
    {
        if (e.Button == MouseButtons.Left) dragging = false;
    }

    foreach (Control ctrl in new Control[] { form, panel, label })
    {
        ctrl.MouseDown += OnMouseDown;
        ctrl.MouseMove += OnMouseMove;
        ctrl.MouseUp += OnMouseUp;
    }

    form.KeyDown += (_, e) =>
    {
        if (e.KeyCode == Keys.Escape) form.Close();
    };

    string GetTempBar()
    {
        if (computer == null)
            return string.IsNullOrWhiteSpace(openError) ? "Brak dostepu do czujnikow" : $"Blad: {openError}";

        var parts = new List<string>();
        try
        {
            foreach (var hw in computer.Hardware)
            {
                hw.Update();
                foreach (var sub in hw.SubHardware)
                {
                    sub.Update();
                    foreach (var s in sub.Sensors)
                    {
                        if (s.SensorType == SensorType.Temperature && s.Value.HasValue)
                        {
                            parts.Add($"{s.Name}: {Math.Round(s.Value.Value, 1):0.0} C");
                        }
                    }
                }

                foreach (var s in hw.Sensors)
                {
                    if (s.SensorType == SensorType.Temperature && s.Value.HasValue)
                    {
                        parts.Add($"{s.Name}: {Math.Round(s.Value.Value, 1):0.0} C");
                    }
                }
            }
        }
        catch (Exception ex)
        {
            return $"Blad odczytu: {ex.GetType().Name}: {ex.Message}";
        }

        return parts.Count == 0
            ? "Brak odczytow temperatur"
            : string.Join("  |  ", parts.Take(14));
    }

    var timer = new System.Windows.Forms.Timer { Interval = 2000 };
    timer.Tick += (_, __) => label.Text = GetTempBar();

    form.Shown += (_, __) =>
    {
        label.Text = GetTempBar();
        timer.Start();
    };

    form.FormClosed += (_, __) =>
    {
        timer.Stop();
        timer.Dispose();
        notify.Visible = false;
        notify.Dispose();
        computer?.Close();
    };

    Application.Run(form);
}
}