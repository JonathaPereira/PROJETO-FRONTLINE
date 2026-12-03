param(
    [switch]$DebugBuild = $false
)

$ErrorActionPreference = 'Stop'
$godot = 'C:\Users\Jonatha\Tools\Godot_4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe'
$proj  = Resolve-Path (Join-Path $PSScriptRoot '..')
$tpl   = Join-Path $env:APPDATA 'Godot\export_templates\4.7.2.stable'
$outDir = Join-Path $proj 'builds'

if (-not (Test-Path $godot)) {
    Write-Error "Godot 4.7.2 nao encontrada em: $godot"
}

if (-not (Test-Path $tpl)) {
    Write-Host "Templates de exportacao Godot 4.7.2.stable nao encontrados em: $tpl" -ForegroundColor Yellow
    Write-Host "Para exportar o .exe standalone:"
    Write-Host "  1) Abra a Godot 4.7.2 -> Editor -> Manage Export Templates -> Download and Install."
    Write-Host "  2) Reexecute este script: powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1"
    exit 2
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$flag = if ($DebugBuild) { '--export-debug' } else { '--export-release' }
$exeOut = Join-Path $outDir 'ProjetoFrontline.exe'

Write-Host "Exportando Projeto Frontline ($flag)..."
& $godot --headless --path $proj $flag "Windows Desktop" $exeOut
if ($LASTEXITCODE -ne 0) {
    Write-Error "Falha na exportacao (exit code $LASTEXITCODE)."
}

Write-Host "Build concluida com sucesso em: $exeOut" -ForegroundColor Green
