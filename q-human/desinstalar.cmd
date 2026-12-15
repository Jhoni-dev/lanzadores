@echo off
rem Borra lo que Q-Human guardo en este equipo (%LOCALAPPDATA%\Q-Human). No toca los proyectos ni la base de datos.
setlocal
if not defined LOCALAPPDATA (
  echo Windows no indica donde estan tus datos ^(LOCALAPPDATA^). No se borro nada.
  pause
  exit /b 1
)
set "DATOS=%LOCALAPPDATA%\Q-Human"

echo Desinstalar Q-Human
echo.
echo Se borran el acceso directo del escritorio y lo que hay en "%DATOS%".
echo No se borran la base de datos ni los proyectos, que pueden tener trabajo sin subir:
powershell -NoProfile -Command "$r = Get-Content -LiteralPath (Join-Path $env:DATOS 'rutas.json') -Raw -Encoding UTF8 | ConvertFrom-Json; if ($r) { '  ' + $r.back; '  ' + $r.front }" <nul 2>nul
echo.
set "SEGUIR="
set /p "SEGUIR=Continuar? [s/N]: "
if /i not "%SEGUIR:~0,1%"=="s" (
  echo No se borro nada.
  pause
  exit /b 1
)

rem Con Q-Human abierto, registros\en-uso esta en uso y Windows no deja renombrar la carpeta: asi no queda a medias.
if exist "%DATOS%\registros.borrar\" rd /s /q "%DATOS%\registros.borrar"
if exist "%DATOS%\registros\" ren "%DATOS%\registros" registros.borrar 2>nul
if exist "%DATOS%\registros\" (
  echo Q-Human esta abierto. Cierralo y vuelve a intentarlo. No se borro nada.
  pause
  exit /b 1
)
if exist "%DATOS%\registros.borrar\" rd /s /q "%DATOS%\registros.borrar"
del /q "%DATOS%\opciones.txt" "%DATOS%\rutas.json" 2>nul
if exist "%DATOS%\base-a-medias.txt" echo La base de datos quedo a medio crear. Se conserva ese aviso por si vuelves a instalar Q-Human.

rem Sin archivos, rd la quita; con respaldos, falla y se pregunta.
rd "%DATOS%\respaldos" 2>nul
if not exist "%DATOS%\respaldos\" goto final
echo.
echo Hay respaldos de la base de datos, con datos personales:
dir /b "%DATOS%\respaldos"
set "RESPALDOS="
set /p "RESPALDOS=Borrarlos tambien? No se pueden recuperar. [s/N]: "
if /i "%RESPALDOS:~0,1%"=="s" rd /s /q "%DATOS%\respaldos"
:final

rem Solo si abre este lanzador: otro acceso directo con el mismo nombre se respeta.
powershell -NoProfile -Command "$l = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Q-Human.lnk'; if ((Test-Path -LiteralPath $l) -and (New-Object -ComObject WScript.Shell).CreateShortcut($l).TargetPath -match '\\(arrancar\.cmd|Q-Human\.exe)$') { Remove-Item -LiteralPath $l }" <nul

rem Sin /s: si queda algo mas, la carpeta se conserva.
rd "%DATOS%" 2>nul
echo.
if exist "%DATOS%\" echo Listo. Se conserva lo que queda en "%DATOS%".
if not exist "%DATOS%\" echo Listo.
echo Ya puedes borrar la carpeta de este lanzador: "%~dp0"
pause
