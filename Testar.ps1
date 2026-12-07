param(
    [ValidateSet('QUICK', 'INTEGRATION', 'ECOLOGY', 'PERFORMANCE', 'SCALE', 'FULL')]
    [string]$PerfilSuite,
    [switch]$Grafico,
    [switch]$Regional,
    [switch]$CapturarGenoma,
    [switch]$Rapido,
    [switch]$Hidrologia,
    [switch]$Persistencia,
    [switch]$Prolongado,
    [switch]$Memoria,
    [ValidateRange(60, 600)]
    [int]$TempoGrafico = 180,
    [string]$Relatorio,
    [long]$Seed,
    [ValidatePattern('^-?\d+,-?\d+$')]
    [string]$Chunk
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools/Godot.ps1')
. (Join-Path $PSScriptRoot 'tools/Relatorio.ps1')
Assert-Godot
if (-not $Relatorio) { $Relatorio = Join-Path $ProjectPath '.godot/stability/reports' }
if ($PerfilSuite -in @('QUICK', 'INTEGRATION')) { $Rapido = $true }
if ($PerfilSuite -eq 'ECOLOGY') { $Prolongado = $true }
if ($PerfilSuite -eq 'FULL') { $Grafico = $true }
$results = [Collections.Generic.List[object]]::new()
$options = @{}
foreach ($key in $PSBoundParameters.Keys) { $options[$key] = [string]$PSBoundParameters[$key] }

function Invoke-GodotTest {
    param([string]$Name, [switch]$Interactive, [string[]]$UserArguments)

    $log = Join-Path ([IO.Path]::GetTempPath()) ("ProceduralWorld-test-{0}.log" -f [guid]::NewGuid())
    $arguments = @('--path', '.', '--log-file', ('"{0}"' -f $log), '--script', "res://tests/$Name")
    $timeout = 45000
    if ($Interactive) {
        $arguments += @('--audio-driver', 'Dummy', '--quit-after', [string]($TempoGrafico * 120), '--', '--benchmark')
        if ($CapturarGenoma) { $arguments += '--capture-genome' }
        if ($UserArguments) { $arguments += $UserArguments }
        $timeout = $TempoGrafico * 1000
    } else {
        $arguments += @('--headless', '--fixed-fps', '60', '--max-fps', '0', '--quit-after', '10000')
        if ($Name -eq 'test_flora.gd') { $timeout = 120000 }
        if ($Name -in @('test_global_genome.gd', 'test_ecological_integration.gd')) { $timeout = 120000 }
        if ($Rapido -and -not $Memoria) { $UserArguments += '--quick-tests' }
        if ($Prolongado) {
            $UserArguments += '--long-stability'
            $timeout = 240000
        }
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
        $passed = $finished -and $process.ExitCode -eq 0 -and
            -not ($output -match '(^|\s)(?:SCRIPT )?ERROR:') -and
            ($output -match '^[^:]+: (?:\d+ seeds, )?0 falhas\.$')
        $results.Add(@{ name = $Name; seconds = $watch.Elapsed.TotalSeconds; exitCode = $process.ExitCode
            passed = [bool]$passed; output = $output; arguments = $UserArguments })
        if (-not $finished) {
            throw "Tempo limite atingido em $Name."
        }
        if (-not $passed) {
            throw "Falha em $Name (Godot: $($process.ExitCode))."
        }
    } finally {
        $process.Dispose()
        if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log }
    }
}

function Invoke-Validation {
    $suite = [Diagnostics.Stopwatch]::StartNew()
    $modes = @($Hidrologia, $Persistencia, $Prolongado, $Memoria).Where({ $_ })
    if ($modes.Count -gt 1) { throw 'Escolha um modo específico de teste por execução.' }
    if (-not $Hidrologia -and ($options.ContainsKey('Seed') -or $options.ContainsKey('Chunk'))) {
        throw 'Use -Hidrologia para escolher seed e chunk.'
    }

    if ($PerfilSuite -eq 'PERFORMANCE') {
        & (Join-Path $PSScriptRoot 'Medir.ps1') -Perfil Leve -Ceu -Clima -Fundacao -Solo -Relatorio $Relatorio
        $results.Add(@{ name = 'Medir.ps1'; exitCode = $LASTEXITCODE; seconds = $suite.Elapsed.TotalSeconds; passed = ($LASTEXITCODE -eq 0) })
        if ($LASTEXITCODE -ne 0) { throw 'Benchmark do perfil PERFORMANCE falhou.' }
    } elseif ($PerfilSuite -eq 'SCALE') {
        Invoke-GodotTest -Name 'test_global_genome.gd' -UserArguments @('--scale-only')
    } elseif ($Hidrologia) {
        $filter = @()
        if ($options.ContainsKey('Seed')) { $filter += "--seed=$Seed" }
        if ($options.ContainsKey('Chunk')) { $filter += "--chunk=$Chunk" }
        Invoke-GodotTest -Name 'test_hydrology_audit.gd' -UserArguments $filter
    } else {
        $tests = @(Get-ChildItem -LiteralPath (Join-Path $ProjectPath 'tests') -Filter 'test_*.gd' -File | Sort-Object Name)
        if ($Persistencia) { $tests = @($tests | Where-Object Name -In @('test_finite_streaming.gd', 'test_world_ecology.gd', 'test_world_geography.gd', 'test_world_time.gd')) }
        if ($PerfilSuite -eq 'QUICK') { $tests = @($tests | Where-Object Name -In @('test_terrain.gd', 'test_world_time.gd', 'test_simulation_scheduler.gd', 'test_finite_streaming.gd', 'test_foundation.gd', 'test_regional_biome_atlas.gd', 'test_regional_world.gd')) }
        if ($PerfilSuite -eq 'INTEGRATION') { $tests = @($tests | Where-Object Name -In @('test_ecological_integration.gd', 'test_hydrology_audit.gd', 'test_climate_grid.gd', 'test_world_ecology.gd', 'test_soil_resources.gd')) }
        if ($Prolongado) { $tests = @($tests | Where-Object Name -In @('test_flora.gd', 'test_world_ecology.gd', 'test_climate_grid.gd', 'test_soil_resources.gd', 'test_global_genome.gd', 'test_ecological_integration.gd', 'test_regional_world.gd')) }
        if ($Memoria) { $tests = @($tests | Where-Object Name -EQ 'test_streaming.gd') }
        if ($tests.Count -eq 0) { throw 'Nenhum teste encontrado.' }
        foreach ($test in $tests) { Invoke-GodotTest -Name $test.Name }
    }
    if ($Grafico) { Invoke-GodotTest -Name 'graphics_smoke.gd' -Interactive }
    if ($Regional) { Invoke-GodotTest -Name 'regional_graphics_smoke.gd' -Interactive -UserArguments @('--regional') }
    Write-Host ('Suite concluida em {0:F2} s.' -f $suite.Elapsed.TotalSeconds)
}

$suitePassed = $false
try {
    Invoke-Validation
    $suitePassed = $true
} finally {
    Write-StabilityReport -Directory $Relatorio -Kind 'testes' -Options $options -Results $results.ToArray() -Passed $suitePassed
}
exit 0
