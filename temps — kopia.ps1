Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$dllPath = "D:\Program Files (x86)\LibreHardwareMonitor\LibreHardwareMonitorLib.dll"
Add-Type -Path $dllPath

$computer = New-Object LibreHardwareMonitor.Hardware.Computer
$computer.IsMotherboardEnabled = $true
$computer.IsCpuEnabled = $true
$computer.IsGpuEnabled = $true
$computer.IsStorageEnabled = $true
$computer.Open()

$form = New-Object System.Windows.Forms.Form
$form.Text = "Temperatury"
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$form.Location = New-Object System.Drawing.Point(20, 8)
$form.Size = New-Object System.Drawing.Size(1880, 34)
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.Opacity = 1.0
$form.BackColor = [System.Drawing.Color]::Magenta
$form.TransparencyKey = [System.Drawing.Color]::Magenta

$panel.BackColor = [System.Drawing.Color]::Magenta
$label.BackColor = [System.Drawing.Color]::Transparent
$panel = New-Object System.Windows.Forms.Panel
$panel.Dock = [System.Windows.Forms.DockStyle]::Fill
$panel.Padding = New-Object System.Windows.Forms.Padding(12, 6, 12, 6)
$panel.BackColor = [System.Drawing.Color]::FromArgb(29, 21, 43)
$form.Controls.Add($panel)
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$exitItem = $menu.Items.Add("Zamknij")
$exitItem.Add_Click({ [System.Windows.Forms.Application]::Exit() })

$label = New-Object System.Windows.Forms.Label
$label.Dock = [System.Windows.Forms.DockStyle]::Fill
$label.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
$label.ForeColor = [System.Drawing.Color]::FromArgb(238, 228, 255)
$label.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
$label.Text = "Ladowanie..."
$panel.Controls.Add($label)

$script:dragging = $false
$script:dragOffset = [System.Drawing.Point]::Empty

$mouseDownHandler = {
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $script:dragging = $true
        $script:dragOffset = New-Object System.Drawing.Point($e.X, $e.Y)
    } elseif ($e.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
        $form.Close()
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
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $script:dragging = $false
    }
}

foreach ($ctrl in @($form, $panel, $label)) {
    $ctrl.Add_MouseDown($mouseDownHandler)
    $ctrl.Add_MouseMove($mouseMoveHandler)
    $ctrl.Add_MouseUp($mouseUpHandler)
}

$form.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
        $form.Close()
    }
})

function Get-TempBar {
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
    if ($parts.Count -eq 0) {
        return "Brak odczytow temperatur"
    }
    return (($parts | Select-Object -First 14) -join "  |  ")
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
    $label.Text = Get-TempBar
})

$form.Add_Shown({
    $label.Text = Get-TempBar
    $timer.Start()
})

$form.Add_FormClosed({
    $timer.Stop()
    $timer.Dispose()
    $computer.Close()
})

[void][System.Windows.Forms.Application]::Run($form)