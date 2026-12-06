Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- BEZ zadnego Add-Type z kodem C# - tylko czysty PowerShell, PS2EXE to lubi ---

$dllPath = "D:\Program Files (x86)\LibreHardwareMonitor\LibreHardwareMonitorLib.dll"
if (Test-Path $dllPath) {
    Add-Type -Path $dllPath
    $computer = New-Object LibreHardwareMonitor.Hardware.Computer
    $computer.IsMotherboardEnabled = $true
    $computer.IsCpuEnabled = $true
    $computer.IsGpuEnabled = $true
    $computer.IsStorageEnabled = $true
    $computer.Open()
} else { $computer = $null }

# ---------- OKNO - JASNE SZKLO, BEZ MLEKA ----------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Temperatury"
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$form.Location = New-Object System.Drawing.Point(20, 8)
$form.Size = New-Object System.Drawing.Size(1880, 34)
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.KeyPreview = $true

# Szklo a nie mleko: biale tlo + niska kryjaca warstwa.
# Opacity 0.62 = duzo prześwitu, 0.75 = wiecej krycia. NIE dawaj 0.88-1.0, bo wtedy robi sie mleko.
$form.BackColor = [System.Drawing.Color]::FromArgb(255, 255, 255)
$form.Opacity = 0.62

# Zaokraglona pigulka - czysty PowerShell, bez klasy C#
$path = New-Object System.Drawing.Drawing2D.GraphicsPath
$path.AddArc(0, 0, 34, 34, 180, 90)
$path.AddArc(($form.Width - 34), 0, 34, 34, 270, 90)
$path.AddArc(($form.Width - 34), ($form.Height - 34), 34, 34, 0, 90)
$path.AddArc(0, ($form.Height - 34), 34, 34, 90, 90)
$path.CloseAllFigures()
$form.Region = New-Object System.Drawing.Region($path)

# ---------- PANEL ----------
$panel = New-Object System.Windows.Forms.Panel
$panel.Dock = [System.Windows.Forms.DockStyle]::Fill
$panel.Padding = New-Object System.Windows.Forms.Padding(14, 6, 14, 6)
$panel.BackColor = [System.Drawing.Color]::Transparent
$form.Controls.Add($panel)

# ---------- MENU PPM -> ZAMKNIJ ----------
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$exitItem = $menu.Items.Add("Zamknij")
$exitItem.Add_Click({ [System.Windows.Forms.Application]::Exit() })
$form.ContextMenuStrip = $menu
$panel.ContextMenuStrip = $menu

$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = [System.Drawing.SystemIcons]::Information
$notify.Visible = $true
$notify.Text = "Temps"
$notify.ContextMenuStrip = $menu

# ---------- NAPIS - CZARNY ----------
$label = New-Object System.Windows.Forms.Label
$label.Dock = [System.Windows.Forms.DockStyle]::Fill
$label.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
$label.BackColor = [System.Drawing.Color]::Transparent
$label.ForeColor = [System.Drawing.Color]::FromArgb(18, 18, 20)
$label.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$label.Text = "Ladowanie..."
$label.ContextMenuStrip = $menu
$panel.Controls.Add($label)

# ---------- PRZECIAGANIE (tylko LPM) ----------
$script:dragging = $false
$script:dragOffset = [System.Drawing.Point]::Empty
$mouseDownHandler = {
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $script:dragging = $true
        $script:dragOffset = New-Object System.Drawing.Point($e.X, $e.Y)
    }
}
$mouseMoveHandler = {
    param($sender, $e)
    if ($script:dragging) {
        $form.Location = New-Object System.Drawing.Point(
            ($form.Left + $e.X - $script:dragOffset.X),
            ($form.Top + $e.Y - $script:dragOffset.Y)
        )
    }
}
$mouseUpHandler = {
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $script:dragging = $false }
}
foreach ($ctrl in @($form, $panel, $label)) {
    $ctrl.Add_MouseDown($mouseDownHandler)
    $ctrl.Add_MouseMove($mouseMoveHandler)
    $ctrl.Add_MouseUp($mouseUpHandler)
}
$form.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { $form.Close() }
})

# ---------- TEMPERATURY ----------
function Get-TempBar {
    if ($null -eq $computer) { return "Brak LibreHardwareMonitorLib.dll" }
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($hw in $computer.Hardware) {
        $hw.Update()
        foreach ($sub in $hw.SubHardware) {
            $sub.Update()
            foreach ($s in $sub.Sensors) {
                if ($s.SensorType -eq [LibreHardwareMonitor.Hardware.SensorType]::Temperature -and $null -ne $s.Value) {
                    $val = [math]::Round([double]$s.Value, 1).ToString("0.0")
                    $parts.Add(("{0}: {1} C" -f $s.Name, $val))
                }
            }
        }
        foreach ($s in $hw.Sensors) {
            if ($s.SensorType -eq [LibreHardwareMonitor.Hardware.SensorType]::Temperature -and $null -ne $s.Value) {
                $val = [math]::Round([double]$s.Value, 1).ToString("0.0")
                $parts.Add(("{0}: {1} C" -f $s.Name, $val))
            }
        }
    }
    if ($parts.Count -eq 0) { return "Brak odczytow temperatur" }
    return (($parts | Select-Object -First 14) -join "  |  ")
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({ $label.Text = Get-TempBar })
$form.Add_Shown({ $label.Text = Get-TempBar; $timer.Start() })
$form.Add_FormClosed({
    $timer.Stop(); $timer.Dispose()
    $notify.Visible = $false; $notify.Dispose()
    if ($null -ne $computer) { $computer.Close() }
})
[void][System.Windows.Forms.Application]::Run($form)
