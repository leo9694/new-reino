$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Godot.ps1')

if ((Test-Path -LiteralPath $GodotConsole) -and (Test-Path -LiteralPath $GodotGui)) {
    & $GodotConsole --version
    exit $LASTEXITCODE
}
$ProgressPreference = 'SilentlyContinue'
$zip = Join-Path $env:TEMP "ProceduralWorld-Godot-$GodotVersion-$PID.zip"
$download = "https://downloads.godotengine.org/?version=$GodotVersion&flavor=stable&slug=win64.exe.zip&platform=windows.64"
$staging = Join-Path $env:TEMP "ProceduralWorld-Godot-$GodotVersion-$PID"
try {
    Invoke-WebRequest -UseBasicParsing -Uri $download -OutFile $zip
    Expand-Archive -LiteralPath $zip -DestinationPath $staging
    foreach ($target in @($GodotConsole, $GodotGui)) {
        $candidate = Join-Path $staging (Split-Path -Leaf $target)
        $signature = Get-AuthenticodeSignature -LiteralPath $candidate
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '^CN=Prehensile Tales B\.V\.') {
            throw "Assinatura Godot invalida: $candidate"
        }
    }
    New-Item -ItemType Directory -Path $GodotHome -Force | Out-Null
    Get-ChildItem -LiteralPath $staging -File | Copy-Item -Destination $GodotHome -Force
} finally {
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
    if (Test-Path -LiteralPath $staging) {
        Get-ChildItem -LiteralPath $staging -File | Remove-Item
        Remove-Item -LiteralPath $staging
    }
}
Assert-Godot
& $GodotConsole --version
exit $LASTEXITCODE
