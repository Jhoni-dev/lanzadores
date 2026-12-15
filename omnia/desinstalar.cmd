@echo off
rem Borra lo que OMNIA guardo en este equipo (%LOCALAPPDATA%\OMNIA). No toca los proyectos ni la base de datos.
setlocal
if not defined LOCALAPPDATA (
  echo Windows no indica donde estan tus datos ^(LOCALAPPDATA^). No se borro nada.
  pause
  exit /b 1
)
set "DATOS=%LOCALAPPDATA%\OMNIA"

echo Desinstalar OMNIA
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

rem Con OMNIA abierto, registros\en-uso esta en uso y Windows no deja renombrar la carpeta: asi no queda a medias.
if exist "%DATOS%\registros.borrar\" rd /s /q "%DATOS%\registros.borrar"
if exist "%DATOS%\registros\" ren "%DATOS%\registros" registros.borrar 2>nul
if exist "%DATOS%\registros\" (
  echo OMNIA esta abierto. Cierralo y vuelve a intentarlo. No se borro nada.
  pause
  exit /b 1
)
if exist "%DATOS%\registros.borrar\" rd /s /q "%DATOS%\registros.borrar"
del /q "%DATOS%\opciones.txt" "%DATOS%\rutas.json" 2>nul

rem Solo si abre este lanzador: otro acceso directo con el mismo nombre se respeta.
powershell -NoProfile -Command "$l = Join-Path ([Environment]::GetFolderPath('Desktop')) 'OMNIA.lnk'; if ((Test-Path -LiteralPath $l) -and (New-Object -ComObject WScript.Shell).CreateShortcut($l).TargetPath -match '\\(arrancar\.cmd|OMNIA\.exe)$') { Remove-Item -LiteralPath $l }" <nul

rem Sin /s: si queda algo mas, la carpeta se conserva.
rd "%DATOS%" 2>nul
echo.
if exist "%DATOS%\" echo Listo. Se conserva lo que queda en "%DATOS%".
if not exist "%DATOS%\" echo Listo.
echo Ya puedes borrar la carpeta de este lanzador: "%~dp0"
pause
