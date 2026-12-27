@echo off
rem Model folders editor (extra_model_paths.yaml) - AcademiaSD
cd /d "%~dp0"
if not exist "%~dp0_tools\ModelPaths_Editor_AcademiaSD.ps1" (
  echo Missing _tools\ModelPaths_Editor_AcademiaSD.ps1 - extract the whole ZIP first / Falta ese archivo: descomprime el ZIP completo.
  pause
  exit /b 1
)
start "" powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0_tools\ModelPaths_Editor_AcademiaSD.ps1" %*
