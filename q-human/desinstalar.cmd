@echo off
rem Desinstala Q-Human (desinstalar.ps1) y, al final, se borra a si mismo.
setlocal
set "YO=%~f0"
set "CARPETA=%~dp0"

if not exist "%~dp0desinstalar.ps1" (
  echo Falta desinstalar.ps1. Si abriste el .zip sin extraerlo, extraelo completo y vuelve a intentarlo.
  pause
  exit /b 1
)

set "PS="
for %%P in (powershell "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" pwsh "%ProgramFiles%\PowerShell\7\pwsh.exe") do (
  if not defined PS %%P -NoProfile -Command "exit [int]($PSVersionTable.PSVersion.Major -lt 5)" <nul >nul 2>nul && set "PS=%%~P"
)
if not defined PS (
  echo No se encontro PowerShell 5 o superior en este equipo, o esta bloqueado. No se borro nada.
  pause
  exit /b 1
)

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0desinstalar.ps1"
set "SALIDA=%ERRORLEVEL%"
pause
rem 10: se borro el lanzador y solo queda este archivo.
if not "%SALIDA%"=="10" exit /b %SALIDA%
rem Fuera de la carpeta, para poder quitarla. (goto) cierra el .cmd antes de borrarlo: lo que sigue ya esta leido.
cd /d "%SystemRoot%"
(goto) 2>nul & del "%YO%" & rd "%CARPETA%" 2>nul
