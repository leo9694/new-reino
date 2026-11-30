param(
    [switch]$Editor,
    [switch]$Finito,
    [ValidatePattern('^[1-9][0-9]{2,3}x[1-9][0-9]{2,3}$')]
    [string]$Resolucao
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools/Godot.ps1')
Assert-Godot
$arguments = @('--path', '.')
if ($Editor) { $arguments += '--editor' }
if ($Finito) { $arguments += @('--scene', 'res://scenes/terrain_demo.tscn') }
if ($Resolucao) { $arguments += @('--resolution', $Resolucao, '--', '--native-resolution') }
Start-Process -FilePath $GodotGui -WorkingDirectory $ProjectPath -ArgumentList $arguments
