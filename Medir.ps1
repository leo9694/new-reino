param(
    [ValidateSet('Ultra', 'Leve', 'Equilibrado', 'Alto')]
    [string]$Perfil = 'Leve',
    [switch]$ResolucaoDoPerfil,
    [switch]$Referencia,
    [switch]$Capturar,
    [switch]$Vegetacao,
    [switch]$Arte,
    [switch]$Sombras,
    [switch]$Pintura,
    [switch]$Paisagem,
    [switch]$Campos,
    [switch]$Materiais,
    [switch]$Ceu,
    [switch]$Biomas,
    [switch]$Hidrologia,
    [switch]$Fundacao,
    [switch]$Clima,
    [switch]$Solo,
    [switch]$Regional,
    [switch]$Luminescencia,
    [switch]$Travessia,
    [long]$Seed,
    [switch]$EscalaGenetica,
    [ValidateSet(10, 30, 60)]
    [int]$ExploracaoMinutos,
    [ValidateRange(60, 180)]
    [int]$PreparacaoSegundos,
    [string]$Relatorio
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools/Godot.ps1')
. (Join-Path $PSScriptRoot 'tools/Relatorio.ps1')
Assert-Godot
if (-not $Relatorio) { $Relatorio = Join-Path $ProjectPath '.godot/stability/reports' }
$options = @{ profile = $Perfil; resolution = '1280x720' }
foreach ($key in $PSBoundParameters.Keys) { $options[$key] = [string]$PSBoundParameters[$key] }
$log = Join-Path $env:TEMP "ProceduralWorld-benchmark-$PID.log"
$script = if ($Referencia) { 'res://benchmarks/measure.gd' } elseif ($EscalaGenetica) { 'res://benchmarks/measure_flora_scale.gd' } else { 'res://benchmarks/measure_world.gd' }
$arguments = @('--path', '.', '--audio-driver', 'Dummy', '--resolution', '1280x720', '--log-file', ('"{0}"' -f $log),
    '--script', $script, '--', '--benchmark')
if ($Perfil -eq 'Ultra') { $arguments += '--ultra' }
if ($Perfil -eq 'Equilibrado') { $arguments += '--balanced' }
if ($Perfil -eq 'Alto') { $arguments += '--high' }
if ($ResolucaoDoPerfil -and -not $Referencia) { $arguments += '--profile-resolution' }
if ($Capturar -and -not $Referencia) { $arguments += '--capture' }
if ($Vegetacao -and -not $Referencia) { $arguments += '--vegetation' }
if ($Arte -and -not $Referencia) { $arguments += '--art' }
if ($Sombras -and -not $Referencia) { $arguments += '--shadow-benchmark' }
if ($Pintura -and -not $Referencia) { $arguments += '--painter-benchmark' }
if ($Paisagem -and -not $Referencia) { $arguments += '--landscape' }
if ($Campos -and -not $Referencia) { $arguments += '--fields' }
if ($Materiais -and -not $Referencia) { $arguments += '--materials' }
if ($Ceu -and -not $Referencia) { $arguments += '--sky' }
if ($Biomas -and -not $Referencia) { $arguments += '--biome-detail' }
if ($Hidrologia -and -not $Referencia) { $arguments += '--hydrology' }
if ($Fundacao -and -not $Referencia) { $arguments += '--foundation' }
if ($Clima -and -not $Referencia) { $arguments += '--climate' }
if ($Solo -and -not $Referencia) { $arguments += '--soil' }
if ($Regional -and -not $Referencia) { $arguments += '--regional' }
if ($Luminescencia) { $arguments += @('--regional', '--luminous-biome') }
if ($Travessia -and -not $Referencia) { $arguments += '--travel-only' }
if ($PSBoundParameters.ContainsKey('Seed')) { $arguments += "--seed=$Seed" }
if ($ExploracaoMinutos -gt 0 -and -not $Referencia) { $arguments += "--endurance-minutes=$ExploracaoMinutos" }
if ($PSBoundParameters.ContainsKey('PreparacaoSegundos') -and -not $Referencia) {
    $arguments += "--settle-seconds=$PreparacaoSegundos"
}
$process = Start-Process -FilePath $GodotGui -WorkingDirectory $ProjectPath -ArgumentList $arguments -PassThru
$peakWorkingSet = 0L
$watch = [Diagnostics.Stopwatch]::StartNew()
$passed = $false
$output = @()
try {
    $timeout = if ($Referencia) { 110 } elseif ($ExploracaoMinutos -gt 0) { 60 * $ExploracaoMinutos + 300 } elseif ($Fundacao -or $Clima -or $Solo) { 420 } else { 225 }
    if ($PSBoundParameters.ContainsKey('PreparacaoSegundos') -and -not $Referencia) {
        $timeout += 4 * ($PreparacaoSegundos - 60)
    }
    $deadline = [DateTime]::UtcNow.AddSeconds($timeout)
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
        [void]$process.WaitForExit(5000)
        if (Test-Path -LiteralPath $log) {
            $output = @(Get-Content -LiteralPath $log -Encoding UTF8)
            $output | ForEach-Object { Write-Host $_ }
        }
        throw "Benchmark excedeu $timeout segundos."
    }
    $process.WaitForExit()
    $output = @(Get-Content -LiteralPath $log -Encoding UTF8)
    $output | ForEach-Object { Write-Host $_ }
    Write-Host ('Pico de RAM residente do processo (MiB): {0:F1}' -f ($peakWorkingSet / 1MB))
    $passed = $process.ExitCode -eq 0 -and -not ($output -match '(^|\s)(ERROR|SCRIPT ERROR):')
} finally {
    $scenarios = [ordered]@{}
    foreach ($line in $output) {
        if ($line -notmatch '^(\S+) (?:fps|amostras|viewport_cpu_ms|solo_p95_us|consulta_us|memoria_mib)=') { continue }
        $label = $Matches[1]
        if (-not $scenarios.Contains($label)) { $scenarios[$label] = [ordered]@{ name = $label } }
        $scenario = $scenarios[$label]
        foreach ($match in [regex]::Matches($line, '([\w]+)=(-?\d+(?:\.\d+)?)(?=\s|$)')) {
            $scenario[$match.Groups[1].Value] = [double]::Parse($match.Groups[2].Value, [Globalization.CultureInfo]::InvariantCulture)
        }
    }
    $report = @{ name = $script; exitCode = $process.ExitCode; seconds = $watch.Elapsed.TotalSeconds
        peakWorkingSetMiB = [math]::Round($peakWorkingSet / 1MB, 1); scenarios = @($scenarios.Values); output = $output }
    Write-StabilityReport -Directory $Relatorio -Kind 'benchmark' -Options $options -Results @($report) -Passed $passed
    if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue }
    $process.Dispose()
}
exit [int](-not $passed)
