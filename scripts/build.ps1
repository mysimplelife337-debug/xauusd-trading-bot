param(
    [string]$MetaEditorPath = $env:MT5_METAEDITOR_PATH,
    [string]$Source = (Join-Path $PSScriptRoot '..\MQL5\Experts\GoldBot\GoldBot.mq5')
)

$ErrorActionPreference = 'Stop'
$Source = [System.IO.Path]::GetFullPath($Source)
if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
    throw "MQL5 source not found: $Source"
}

if ([string]::IsNullOrWhiteSpace($MetaEditorPath)) {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'MetaTrader 5\MetaEditor64.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'MetaTrader 5\MetaEditor.exe')
    )
    $terminalRoots = @(
        (Join-Path $env:ProgramFiles 'MetaTrader 5'),
        (Join-Path ${env:ProgramFiles(x86)} 'MetaTrader 5')
    )
    foreach ($root in $terminalRoots) {
        if (Test-Path -LiteralPath $root) {
            $found = Get-ChildItem -LiteralPath $root -Filter 'MetaEditor*.exe' -File -Recurse -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($found) { $candidates += $found.FullName }
        }
    }
    $MetaEditorPath = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
}

if ([string]::IsNullOrWhiteSpace($MetaEditorPath) -or -not (Test-Path -LiteralPath $MetaEditorPath -PathType Leaf)) {
    throw 'MetaEditor not found. Set MT5_METAEDITOR_PATH or pass -MetaEditorPath with the full executable path.'
}

$MetaEditorPath = [System.IO.Path]::GetFullPath($MetaEditorPath)
$log = Join-Path (Split-Path -Parent $Source) 'metaeditor-build.log'
Write-Host "Compiling: $Source"
Write-Host "Compiler:  $MetaEditorPath"
# MetaEditor may return a nonzero process code after a successful compile.
Start-Process -FilePath $MetaEditorPath -ArgumentList @('/compile:"' + $Source + '"', '/log:"' + $log + '"') -Wait
$logContent = $null
if (Test-Path -LiteralPath $log) {
    $logContent = Get-Content -LiteralPath $log -Raw
    Write-Output $logContent
} else {
    Write-Warning "MetaEditor did not create the expected log: $log"
}

$binary = [System.IO.Path]::ChangeExtension($Source, '.ex5')
$successfulLog = $logContent -match '(?m)^Result:\s*0 errors,\s*\d+ warnings,'
if (-not $successfulLog -or -not (Test-Path -LiteralPath $binary -PathType Leaf)) {
    throw "Compilation could not be confirmed. Review the MetaEditor log and compile interactively if needed."
}
Write-Host "Compile output exists: $binary"
Write-Host 'MetaEditor log confirms zero compilation errors.'
