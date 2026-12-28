@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Updater.ps1"
set "SHADOW_OPTIMIZER=%~dp0Optimizer.ps1"
powershell.exe -NoProfile -Command "Start-Process powershell.exe -Verb RunAs -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -File '+[char]34+$env:SHADOW_OPTIMIZER+[char]34)"
