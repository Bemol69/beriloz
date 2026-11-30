@echo off
"C:\Program Files\Blender Foundation\Blender 4.5lender.exe" -b --python "%~dp0toolsuild_beriloz.py"
copy /Y "%~dp0exporteriloz.glb" "%~dp0godot\modelseriloz.glb"
