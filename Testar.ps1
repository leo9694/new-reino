param(
    [switch]$Grafico,
    [switch]$Rapido,
    [switch]$Hidrologia,
    [long]$Seed,
    [ValidatePattern('^-?\d+,-?\d+$')]
    [string]$Chunk
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools/Godot.ps1')
Assert-Godot

function Invoke-GodotTest {
    param([string]$Name, [switch]$Interactive, [string[]]$UserArguments)

    $log = Join-Path ([IO.Path]::GetTempPath()) ("ProceduralWorld-test-{0}.log" -f [guid]::NewGuid())
    $arguments = @('--path', '.', '--log-file', ('"{0}"' -f $log), '--script', "res://tests/$Name")
    $timeout = 45000
    if ($Interactive) {
        $arguments += @('--audio-driver', 'Dummy', '--quit-after', '18000', '--', '--benchmark')
        $timeout = 180000
    } else {
        $arguments += @('--headless', '--fixed-fps', '60', '--max-fps', '0', '--quit-after', '10000')
        if ($Rapido) { $UserArguments += '--quick-tests' }
        if ($UserArguments) { $arguments += @('--') + $UserArguments }
    }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $launch = @{
        FilePath = $GodotGui
        WorkingDirectory = $ProjectPath
        ArgumentList = $arguments
        PassThru = $true
    }
    if (-not $Interactive) { $launch.WindowStyle = 'Hidden' }
    $process = Start-Process @launch
    try {
        $finished = $process.WaitForExit($timeout)
        if (-not $finished) {
            Stop-Process -InputObject $process -ErrorAction SilentlyContinue
            $process.WaitForExit()
        }
        $watch.Stop()
        $output = if (Test-Path -LiteralPath $log) { @(Get-Content -LiteralPath $log -Encoding UTF8) } else { @() }
        $output | ForEach-Object { Write-Host $_ }
        Write-Host ('{0} | {1:F2} s' -f $Name, $watch.Elapsed.TotalSeconds)
        if (-not $finished) {
            throw "Tempo limite atingido em $Name."
        }
        if ($process.ExitCode -ne 0 -or
            ($output -match '(^|\s)(?:SCRIPT )?ERROR:') -or
            -not ($output -match '^[^:]+: (?:\d+ seeds, )?0 falhas\.$')) {
            throw "Falha em $Name (Godot: $($process.ExitCode))."
        }
    } finally {
        $process.Dispose()
        if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log }
    }
}

if ($Hidrologia) {
    $filter = @()
    if ($PSBoundParameters.ContainsKey('Seed')) { $filter += "--seed=$Seed" }
    if ($PSBoundParameters.ContainsKey('Chunk')) { $filter += "--chunk=$Chunk" }
    Invoke-GodotTest -Name 'test_hydrology_audit.gd' -UserArguments $filter
    if ($Grafico) { Invoke-GodotTest -Name 'graphics_smoke.gd' -Interactive }
    exit 0
}
if ($PSBoundParameters.ContainsKey('Seed') -or $PSBoundParameters.ContainsKey('Chunk')) {
    throw 'Use -Hidrologia para escolher seed e chunk.'
}

$suite = [Diagnostics.Stopwatch]::StartNew()
$tests = @(Get-ChildItem -LiteralPath (Join-Path $ProjectPath 'tests') -Filter 'test_*.gd' -File | Sort-Object Name)
if ($tests.Count -eq 0) { throw 'Nenhum teste encontrado.' }
foreach ($test in $tests) { Invoke-GodotTest -Name $test.Name }
if ($Grafico) { Invoke-GodotTest -Name 'graphics_smoke.gd' -Interactive }
Write-Host ('Suite concluida em {0:F2} s.' -f $suite.Elapsed.TotalSeconds)
exit 0
