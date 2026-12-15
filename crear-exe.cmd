@echo off
rem Convierte un lanzador en .exe, dentro de su carpeta, con su arrancar.ps1 actual. Repitelo cada vez que cambie.
rem Uso: doble clic y escribir cual, o crear-exe.cmd CARPETA
rem El .exe toma el nombre y el icono del .ico de la carpeta; si no hay, el nombre de la carpeta.
setlocal
set "CSC=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Falta el compilador de .NET Framework 4, que trae Windows 10 y 11.
  if "%~1"=="" pause
  exit /b 1
)

set "CUAL=%~1"
if defined CUAL goto comprobar
echo Lanzadores disponibles:
for /d %%D in ("%~dp0*") do if exist "%%D\arrancar.ps1" echo   %%~nxD
echo.
:preguntar
set "CUAL="
set /p "CUAL=Cual quieres convertir en .exe (vacio cancela): "
if not defined CUAL exit /b 1
set "CUAL=%CUAL:"=%"
:comprobar
set "CARPETA=%~dp0%CUAL%"
if not exist "%CARPETA%\arrancar.ps1" (
  echo No hay ningun lanzador en la carpeta "%CUAL%".
  if "%~1"=="" goto preguntar
  exit /b 1
)

set "NOMBRE="
set "ICONO="
for %%I in ("%CARPETA%\*.ico") do (
  set "NOMBRE=%%~nI"
  set ICONO="/win32icon:%%~fI"
)
if not defined NOMBRE for %%D in ("%CARPETA%") do set "NOMBRE=%%~nxD"

rem Sin bloques con parentesis: los de una ruta como "lanzadores (1)" los cerrarian.
set "EXE=%CARPETA%\%NOMBRE%.exe"
if not exist "%EXE%" goto generar
for %%E in ("%EXE%") do echo Ya existe %%~nxE (%%~tE)
set "REEMPLAZAR="
set /p "REEMPLAZAR=Quieres reemplazarlo? [s/N]: "
if /i "%REEMPLAZAR:~0,1%"=="s" goto generar
echo Se conserva el que ya tenias.
if "%~1"=="" pause
exit /b 1

:generar
set "DATOS=%TEMP%\lanzador-%RANDOM%.cs"
>"%DATOS%" echo [assembly: System.Reflection.AssemblyTitle("%NOMBRE%"), System.Reflection.AssemblyProduct("%NOMBRE%")]
"%CSC%" /nologo /codepage:65001 /target:exe /optimize %ICONO% "/resource:%CARPETA%\arrancar.ps1,arrancar.ps1" "/out:%EXE%" "%~dp0Lanzador.cs" "%DATOS%"
set "SALIDA=%ERRORLEVEL%"
del "%DATOS%"
if not "%SALIDA%"=="0" echo No se pudo generar. Si %NOMBRE%.exe esta abierto, cierralo y repite.
if "%SALIDA%"=="0" echo Listo: "%EXE%"
if "%SALIDA%"=="0" echo Es para este equipo: no lo repartas sin firmar, Defender puede tomarlo por un virus.
if not "%SALIDA%"=="0" goto fin
set "ACCESO="
set /p "ACCESO=Quieres un acceso directo en el escritorio? [s/N]: "
if /i not "%ACCESO:~0,1%"=="s" goto fin
powershell -NoProfile -Command "$l = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) ($env:NOMBRE + '.lnk'))); $l.TargetPath = $env:EXE; $l.WorkingDirectory = $env:CARPETA; $l.Save()" <nul
if errorlevel 1 echo No se pudo crear el acceso directo.
if not errorlevel 1 echo Acceso directo creado en el escritorio.
:fin
if "%~1"=="" pause
exit /b %SALIDA%
