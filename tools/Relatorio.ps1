function Write-StabilityReport {
    param(
        [string]$Directory,
        [string]$Kind,
        [hashtable]$Options,
        [object[]]$Results,
        [bool]$Passed
    )

    $osInfo = Get-CimInstance Win32_OperatingSystem
    $recipe = Get-Content -LiteralPath (Join-Path $ProjectPath 'core/configuration/terrain_settings.gd') -Raw
    $seed = [regex]::Match($recipe, 'const DEFAULT_SEED:\s*int\s*=\s*(\d+)').Groups[1].Value
    $versions = [ordered]@{}
    $versionsSource = Get-Content -LiteralPath (Join-Path $ProjectPath 'core/seeds/world_seed.gd') -Raw
    foreach ($match in [regex]::Matches($versionsSource, 'const (\w*VERSION): int = (\d+)')) {
        $versions[$match.Groups[1].Value] = [int]$match.Groups[2].Value
    }
    $revision = & git -C $ProjectPath rev-parse --short HEAD 2>$null
    $status = & git -C $ProjectPath status --porcelain 2>$null
    $run = [ordered]@{
        date = [DateTimeOffset]::Now.ToString('o')
        kind = $Kind
        passed = $Passed
        revision = $revision
        workingTreeModified = [bool]$status
        engine = $GodotVersion
        operatingSystem = $osInfo.Caption
        processor = @((Get-CimInstance Win32_Processor).Name)
        graphics = @((Get-CimInstance Win32_VideoController).Name)
        physicalRamMiB = [math]::Round($osInfo.TotalVisibleMemorySize / 1024)
        defaultSeed = if ($seed) { [long]$seed } else { $null }
        options = $Options
        generatorVersions = $versions
        results = $Results
    }
    $folder = New-Item -ItemType Directory -Force -Path $Directory
    $origin = Join-Path $folder.FullName ('{0}-{1}-{2}' -f $Kind, [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss'), $PID)
    $run | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath ($origin + '.json') -Encoding utf8
    $lines = @("# $Kind", '', ('Resultado **{0}** · build {1} · Godot {2}' -f $(if ($Passed) { 'PASSOU' } else { 'FALHOU' }), $revision, $GodotVersion))
    foreach ($result in $Results) {
        $lines += @('', "## $($result.name)", '', ('Saída {0} · duração {1:F2} s' -f $result.exitCode, $result.seconds), '', '~~~text')
        $lines += $result.output
        $lines += '~~~'
    }
    $lines | Set-Content -LiteralPath ($origin + '.md') -Encoding utf8
    Write-Host "Relatórios em $origin.json e $origin.md"
}
