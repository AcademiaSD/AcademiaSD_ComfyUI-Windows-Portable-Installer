@echo off
title Triton + SageAttention Installer by AcademiaSD
cd /d "%~dp0"
if not exist "%~dp0_tools\ComfyUI_AcademiaSD.ps1" (
  echo Missing _tools\ComfyUI_AcademiaSD.ps1 - extract the whole ZIP first / Falta ese archivo: descomprime el ZIP completo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_tools\ComfyUI_AcademiaSD.ps1" -Mode Sage %*
echo.
pause
