@echo off
rem Abre una ventana de PowerShell con la API, la cola, las tareas programadas y el frontend (arrancar.ps1).
setlocal

if not exist "%~dp0arrancar.ps1" (
  echo Falta arrancar.ps1. Si abriste el .zip sin extraerlo, extraelo completo y vuelve a intentarlo.
  pause
  exit /b 1
)

rem El primero que responda con la version 5 o superior: el de Windows, aunque no este en el PATH, o PowerShell 7.
set "PS="
for %%P in (powershell "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" pwsh "%ProgramFiles%\PowerShell\7\pwsh.exe") do (
  if not defined PS %%P -NoProfile -Command "exit [int]($PSVersionTable.PSVersion.Major -lt 5)" >nul 2>nul && set "PS=%%~P"
)
if not defined PS (
  echo No se encontro PowerShell 5 o superior en este equipo, o esta bloqueado.
  echo Instalalo desde https://aka.ms/powershell y vuelve a abrir arrancar.cmd.
  pause
  exit /b 1
)

start "OMNIA" "%PS%" -NoProfile -ExecutionPolicy Bypass -NoExit -File "%~dp0arrancar.ps1"
