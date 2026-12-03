$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$commonFiles = Join-Path $env:APPDATA 'MetaQuotes\Terminal\Common\Files'
$form = New-Object System.Windows.Forms.Form
$form.Text = 'GoldBot - Read-only Monitor'
$form.StartPosition = 'CenterScreen'
$form.Size = New-Object System.Drawing.Size(1000, 430)
$form.MinimumSize = New-Object System.Drawing.Size(760, 320)

$summary = New-Object System.Windows.Forms.Label
$summary.Dock = 'Top'
$summary.Height = 42
$summary.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 4)
$summary.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$summary.Text = 'Checking for GoldBot status...'
$form.Controls.Add($summary)

$list = New-Object System.Windows.Forms.ListView
$list.Dock = 'Fill'
$list.View = [System.Windows.Forms.View]::Details
$list.FullRowSelect = $true
$list.GridLines = $true
$list.HideSelection = $false
$list.Columns.Add('Chart', 110) | Out-Null
$list.Columns.Add('Account', 90) | Out-Null
$list.Columns.Add('EA status', 310) | Out-Null
$list.Columns.Add('Open position', 180) | Out-Null
$list.Columns.Add('Floating P/L', 120) | Out-Null
$list.Columns.Add('Updated', 140) | Out-Null
$form.Controls.Add($list)

$footer = New-Object System.Windows.Forms.Label
$footer.Dock = 'Bottom'
$footer.Height = 48
$footer.Padding = New-Object System.Windows.Forms.Padding(10, 6, 10, 6)
$footer.Text = 'Read-only: this monitor cannot enable Algo Trading or place orders. "Ready" means GoldBot may look for a signal; it does not mean a trade is open.'
$form.Controls.Add($footer)

function Get-StatusText($row, [bool]$isStale) {
    if ($row.instance_state -eq 'DETACHED') {
        return 'Detached from chart'
    }
    if ($isStale) {
        return 'No recent update - terminal may be closed'
    }
    if ($row.terminal_connected -ne '1') {
        return 'Paused - MT5 is disconnected'
    }
    if ($row.terminal_algo_allowed -ne '1') {
        return 'Paused - MT5 Algo Trading is off'
    }
    if ($row.account_trading_allowed -ne '1') {
        return 'Paused - account trading is disabled'
    }
    if ($row.bot_mode_allowed -ne '1') {
        return 'Blocked by GoldBot account-mode safety'
    }
    if ($row.account_mode -eq 'Real') {
        return 'WARNING - real account may trade on a signal'
    }
    return 'Ready - demo account may trade on a signal'
}

function Refresh-Monitor {
    $list.BeginUpdate()
    try {
        $list.Items.Clear()
        $files = @(Get-ChildItem -LiteralPath $commonFiles -Filter 'GoldBotStatus_*.csv' -File -ErrorAction SilentlyContinue)
        if ($files.Count -eq 0) {
            $summary.Text = 'Waiting for GoldBot status. Attach the updated GoldBot to an MT5 chart.'
            return
        }

        foreach ($file in $files) {
            $records = @(Import-Csv -LiteralPath $file.FullName -Delimiter ';')
            if ($records.Count -lt 1) {
                continue
            }
            $row = $records[$records.Count - 1]
            $updated = [datetime]::MinValue
            $parsed = [datetime]::TryParseExact(
                $row.updated_local,
                'yyyy.MM.dd HH:mm:ss',
                [Globalization.CultureInfo]::InvariantCulture,
                [Globalization.DateTimeStyles]::None,
                [ref]$updated
            )
            $isStale = -not $parsed -or ((Get-Date) - $updated).TotalSeconds -gt 30
            $status = Get-StatusText $row $isStale

            $position = 'None'
            $floatingPnl = '-'
            if ([int]$row.position_count -gt 0) {
                $position = '{0} {1} @ {2}' -f $row.position_type, $row.position_volume, $row.position_open_price
                $pnl = [double]::Parse($row.position_profit, [Globalization.CultureInfo]::InvariantCulture) +
                       [double]::Parse($row.position_swap, [Globalization.CultureInfo]::InvariantCulture)
                $floatingPnl = '{0:N2} {1}' -f $pnl, $row.account_currency
            }

            $item = New-Object System.Windows.Forms.ListViewItem($row.symbol)
            [void]$item.SubItems.Add($row.account_mode)
            [void]$item.SubItems.Add($status)
            [void]$item.SubItems.Add($position)
            [void]$item.SubItems.Add($floatingPnl)
            [void]$item.SubItems.Add($row.updated_local)
            if ($status -like 'Paused*' -or $status -like 'Blocked*' -or $status -like 'Detached*' -or $status -like 'No recent*') {
                $item.BackColor = [System.Drawing.Color]::LemonChiffon
            } elseif ($status -like 'WARNING*') {
                $item.BackColor = [System.Drawing.Color]::MistyRose
            } elseif ($status -like 'Ready*') {
                $item.BackColor = [System.Drawing.Color]::Honeydew
            }
            [void]$list.Items.Add($item)
        }

        $summary.Text = 'GoldBot status is shown below. This monitor only reads local status files; it cannot control trading.'
    } catch {
        $summary.Text = 'Monitor error: ' + $_.Exception.Message
    } finally {
        $list.EndUpdate()
    }
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 3000
$timer.Add_Tick({ Refresh-Monitor })
$form.Add_Shown({ Refresh-Monitor; $timer.Start() })
$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })
[void]$form.ShowDialog()
