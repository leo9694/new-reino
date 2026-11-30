param([switch]$Grafico)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools/Godot.ps1')
Assert-Godot

foreach ($test in Get-ChildItem -LiteralPath (Join-Path $ProjectPath 'tests') -Filter 'test_*.gd' | Sort-Object Name) {
    $output = & $GodotConsole --headless --quit-after 10000 --path $ProjectPath --script "res://tests/$($test.Name)" 2>&1
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    if ($code -ne 0) { exit $code }
    if (($output -match '(^|\s)(ERROR|SCRIPT ERROR):') -or -not ($output -match '0 falhas\.$')) { exit 1 }
}

if ($Grafico) {
    $output = & $GodotConsole --path $ProjectPath --script res://tests/graphics_smoke.gd --quit-after 5000 2>&1
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    if ($code -ne 0) { exit $code }
    if (($output -match '(^|\s)(ERROR|SCRIPT ERROR):') -or -not ($output -match '0 falhas\.$')) { exit 1 }
}
exit 0
