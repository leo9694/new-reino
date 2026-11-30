$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Godot.ps1')
$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor
$gpu = Get-CimInstance Win32_VideoController
$disk = Get-PSDrive -Name ([IO.Path]::GetPathRoot($ProjectPath).Substring(0, 1))
[pscustomobject]@{
    Windows = "$($os.Caption) ($($os.BuildNumber))"
    CPU = $cpu.Name
    Cores = $cpu.NumberOfCores
    Threads = $cpu.NumberOfLogicalProcessors
    RAM_GiB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
    RAM_available_GiB = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    GPU = ($gpu | ForEach-Object { "$($_.Name) ($($_.DriverVersion))" }) -join ', '
    Disk_available_GiB = [math]::Round($disk.Free / 1GB, 2)
    Git = if (Get-Command git -ErrorAction SilentlyContinue) { git --version } else { 'Ausente' }
    Godot = if (Test-Path -LiteralPath $GodotConsole) { & $GodotConsole --version } else { 'Ausente' }
} | Format-List
