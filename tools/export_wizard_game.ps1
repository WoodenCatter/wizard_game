[CmdletBinding()]
param(
    [string]$InputDsProject = (Join-Path $PSScriptRoot "..\..\inputds"),
    [string]$GodotConsole = "D:\gobot_app\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
)

$gameProject = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$inputDsRoot = (Resolve-Path $InputDsProject).Path
$assetsDirectory = Join-Path $inputDsRoot "app\src\main\assets"
$outputPack = Join-Path $assetsDirectory "wizard_game.pck"

if (-not (Test-Path -LiteralPath $GodotConsole -PathType Leaf)) {
    throw "未找到 Godot 控制台程序：$GodotConsole"
}

New-Item -ItemType Directory -Force -Path $assetsDirectory | Out-Null
& $GodotConsole --headless --path $gameProject --export-pack "Android Debug" $outputPack
if ($LASTEXITCODE -ne 0) {
    throw "Godot PCK 导出失败，退出码：$LASTEXITCODE"
}

$pack = Get-Item -LiteralPath $outputPack
Write-Host ("已导出 {0}（{1:N2} MB）" -f $pack.FullName, ($pack.Length / 1MB))
