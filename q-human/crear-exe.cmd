@echo off
rem Genera Q-Human.exe en esta carpeta, con el arrancar.ps1 actual dentro. Ejecutalo cada vez que cambie arrancar.ps1.
setlocal
set "CSC=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Falta el compilador de .NET Framework 4, que trae Windows 10 y 11.
  pause
  exit /b 1
)
"%CSC%" /nologo /codepage:65001 /target:exe /optimize "/win32icon:%~dp0Q-Human.ico" "/resource:%~dp0arrancar.ps1,arrancar.ps1" "/out:%~dp0Q-Human.exe" "%~dp0Q-Human.cs"
if errorlevel 1 (
  echo No se pudo generar. Si Q-Human.exe esta abierto, cierralo y repite.
  pause
  exit /b 1
)
echo Listo: Q-Human.exe
