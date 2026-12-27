@echo off
chcp 65001 >nul
if not exist "%~dp0instalar.ps1" (
  echo Extraia a pasta inteira do ZIP antes de rodar este arquivo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalar.ps1" -Remover
pause
