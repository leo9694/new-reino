$ProjectPath = Split-Path -Parent $PSScriptRoot
$GodotVersion = '4.7.2'
$GodotHome = Join-Path $env:LOCALAPPDATA "ProceduralWorld/Godot/$GodotVersion"
$GodotConsole = Join-Path $GodotHome "Godot_v$GodotVersion-stable_win64_console.exe"
$GodotGui = Join-Path $GodotHome "Godot_v$GodotVersion-stable_win64.exe"

function Assert-Godot {
    if (-not (Test-Path -LiteralPath $GodotConsole -PathType Leaf) -or
        -not (Test-Path -LiteralPath $GodotGui -PathType Leaf)) {
        throw 'Godot ausente. Execute tools\Preparar.ps1.'
    }
}
