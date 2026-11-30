$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools/Godot.ps1')
Assert-Godot
$log = Join-Path $env:TEMP "ProceduralWorld-benchmark-$PID.log"
$arguments = @('--path', '.', '--resolution', '1280x720', '--log-file', ('"{0}"' -f $log),
    '--script', 'res://benchmarks/measure.gd', '--', '--benchmark')
$process = Start-Process -FilePath $GodotGui -WorkingDirectory $ProjectPath -ArgumentList $arguments -PassThru
$peakWorkingSet = 0L
try {
    $deadline = [DateTime]::UtcNow.AddSeconds(75)
    while (-not $process.HasExited -and [DateTime]::UtcNow -lt $deadline) {
        $process.Refresh()
        if (-not $process.HasExited) {
            $peakWorkingSet = [math]::Max($peakWorkingSet, $process.PeakWorkingSet64)
        }
        Start-Sleep -Milliseconds 100
        $process.Refresh()
    }
    if (-not $process.HasExited) {
        Stop-Process -InputObject $process
        throw 'Benchmark excedeu 75 segundos.'
    }
    $process.WaitForExit()
    $output = Get-Content -LiteralPath $log -Encoding UTF8
    $output | ForEach-Object { Write-Host $_ }
    Write-Host ('Pico de RAM residente do processo (MiB): {0:F1}' -f ($peakWorkingSet / 1MB))
    if ($process.ExitCode -ne 0 -or $output -match '(^|\s)(ERROR|SCRIPT ERROR):') { exit 1 }
} finally {
    if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log }
}
