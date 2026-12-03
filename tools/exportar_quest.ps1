# Exporta el APK de Beriloz para Meta Quest 3 (preset "Meta Quest 3", build con Gradle).
# Uso: & .\tools\exportar_quest.ps1    -> Exportado\Beriloz_Quest3.apk
# Requiere: plantillas 4.7.2, Android SDK y JDK 17 configurados en el editor, y la plantilla de build
# instalada en godot\android (se descomprime de android_source.zip de las plantillas).
$raiz = Split-Path -Parent $PSScriptRoot
$godot = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
$build = Join-Path $raiz "godot\android\build"
if (-not (Test-Path (Join-Path $build "build.gradle"))) {
	$zip = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable\android_source.zip"
	New-Item -ItemType Directory -Force $build | Out-Null
	Expand-Archive $zip $build -Force
	Set-Content (Join-Path $raiz "godot\android\.build_version") "4.7.2.stable" -NoNewline
	New-Item -ItemType File -Force (Join-Path $build ".gdignore") | Out-Null
}
New-Item -ItemType Directory -Force (Join-Path $raiz "Exportado") | Out-Null
Set-Location $raiz
# (03-12) se probo shader_baker: con Android en 4.7.2 la exportacion quedaba colgada al final y no agregaba nada
# (el APK salia del mismo tamano). Se volvio a la exportacion headless; los ubershaders de Godot ya evitan los
# tirones de compilar shaders en el juego.
& $godot --headless --path godot --export-debug "Meta Quest 3" ../Exportado/Beriloz_Quest3.apk
Write-Host "Salida: $LASTEXITCODE"
Get-Item (Join-Path $raiz "Exportado\Beriloz_Quest3.apk") | Select-Object Length, LastWriteTime
