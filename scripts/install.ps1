param(
    [string]$DataPath = $env:MT5_DATA_PATH,
    [string]$Source = (Join-Path $PSScriptRoot '..\MQL5\Experts\GoldBot\GoldBot.mq5')
)

$ErrorActionPreference = 'Stop'
$Source = [System.IO.Path]::GetFullPath($Source)
if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
    throw "MQL5 source not found: $Source"
}

if ([string]::IsNullOrWhiteSpace($DataPath)) {
    $DataPath = Read-Host 'Paste the MT5 data folder shown by File > Open Data Folder'
}
if ([string]::IsNullOrWhiteSpace($DataPath) -or -not (Test-Path -LiteralPath $DataPath -PathType Container)) {
    throw "MT5 data folder not found: $DataPath"
}

$expertsPath = Join-Path $DataPath 'MQL5\Experts\GoldBot'
New-Item -ItemType Directory -Path $expertsPath -Force | Out-Null
$destination = Join-Path $expertsPath 'GoldBot.mq5'
Copy-Item -LiteralPath $Source -Destination $destination -Force
Write-Host "Installed source to: $destination"
Write-Host 'Refresh Navigator in MT5, then compile with MetaEditor (F7) if the EX5 is not present.'
Write-Host 'The installer copies source only; it does not start MT5 or enable automated trading.'
