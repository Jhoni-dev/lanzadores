# Borra Q-Human de este equipo: lo que guardó en %LOCALAPPDATA%\Q-Human, sus accesos directos y el propio lanzador.
# Aparte pregunta por los respaldos y por los proyectos que descargó la opción Automática. Nunca toca la base de datos
# ni los proyectos elegidos a mano. Se abre con desinstalar.cmd. Lo comprueba probar-desinstalar.ps1.
# Guardar en UTF-8 con BOM: PowerShell 5.1 lo necesita para las tildes.
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$nombre = 'Q-Human'
$aqui = $PSScriptRoot
if (-not $env:LOCALAPPDATA) { Write-Host 'Windows no indica dónde están tus datos (LOCALAPPDATA). No se borró nada.'; exit 1 }
$datos = Join-Path $env:LOCALAPPDATA $nombre
$exe = Join-Path $aqui "$nombre.exe"

function Read-Si([string]$pregunta) { "$(Read-Host "$pregunta [s/N]")".Trim() -match '^s' }
# Con rd: quita los enlaces que crean pnpm y Laravel sin seguirlos. Remove-Item de PowerShell 5.1 puede vaciar su destino.
function Remove-Carpeta([string]$ruta) { cmd /c "rd /s /q `"$ruta`"" 2>&1 | Out-Null; -not (Test-Path -LiteralPath $ruta) }

# Abierto: registros\en-uso, o el .exe, están en uso.
foreach ($archivo in (Join-Path $datos 'registros\en-uso'), $exe) {
    if (-not (Test-Path -LiteralPath $archivo)) { continue }
    try { [IO.File]::Open($archivo, 'Open', 'ReadWrite', 'None').Close() }
    catch { Write-Host "$nombre está abierto, o no tienes permiso sobre $archivo. Ciérralo y vuelve a intentarlo. No se borró nada."; exit 1 }
}

# En una copia de git, los scripts son código fuente: solo se borra el .exe.
$enGit = $false
for ($c = $aqui; $c; $c = Split-Path $c) { if (Test-Path -LiteralPath (Join-Path $c '.git')) { $enGit = $true; break } }

# Por qué un proyecto descargado no se puede borrar sin perder trabajo; nada si se puede.
function Get-Motivo([string]$ruta) {
    if (-not (Test-Path -LiteralPath "$ruta\.git" -PathType Container)) { return 'ya no es el repositorio que se descargó' }
    if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) { return 'falta Git para revisar si tiene trabajo sin subir' }
    foreach ($revision in @(
            @('tiene cambios sin confirmar', 'status', '--porcelain', '--untracked-files=normal'),
            @('tiene commits sin subir', 'log', 'HEAD', '--branches', '--not', '--remotes', '--oneline', '-1'),
            @('tiene cambios guardados con git stash', 'stash', 'list'))) {
        $orden = $revision[1..($revision.Count - 1)]
        $salida = git -C $ruta @orden 2>$null
        if ($LASTEXITCODE) { return 'Git no pudo revisarlo' }
        if ($salida) { return $revision[0] }
    }
}
# descargados.txt: una ruta por línea; las guías (AGENTS.md y CLAUDE.md) llevan además |fecha, para respetar las editadas.
$lineas = @(Get-Content -LiteralPath (Join-Path $datos 'descargados.txt') -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ } | Select-Object -Unique)
$descargados = @($lineas | Where-Object { $_ -notmatch '\|' -and (Test-Path -LiteralPath $_) })
$guias = @($lineas | Where-Object { $_ -match '\|' })

Write-Host "Desinstalar $nombre`n"
Write-Host 'Se borra:'
Write-Host "  - Lo que guardó en $datos"
Write-Host '  - Sus accesos directos del escritorio'
if (-not $enGit) { Write-Host "  - El lanzador: $aqui" }
elseif (Test-Path -LiteralPath $exe) { Write-Host "  - $exe (los scripts se quedan: esta carpeta es una copia de git)" }
Write-Host "No se borra la base de datos ni los proyectos que elegiste a mano.`n"
if (-not (Read-Si '¿Continuar?')) { Write-Host 'No se borró nada.'; exit 1 }

$borrables = @()
foreach ($ruta in $descargados) {
    if ($motivo = Get-Motivo $ruta) { Write-Host "`nSe conserva $ruta`: $motivo." } else { $borrables += $ruta }
}
if ($borrables) {
    Write-Host "`nEl lanzador descargó estos proyectos y no tienen código sin subir:"
    $borrables | ForEach-Object { Write-Host "  $_" }
    Write-Host 'Al borrarlos se pierden también su .env (con las claves, como APP_KEY) y los archivos subidos a la aplicación.'
    if (-not (Read-Si '¿Borrarlos también? No se pueden recuperar.')) { $borrables = @() }
}
$conRespaldos = $false
$respaldos = @(Get-ChildItem -LiteralPath "$datos\respaldos" -File -ErrorAction SilentlyContinue)
if ($respaldos) {
    Write-Host "`nHay respaldos de la base de datos, con datos personales:"
    $respaldos | ForEach-Object { Write-Host "  $($_.Name)" }
    $conRespaldos = Read-Si '¿Borrarlos también? No se pueden recuperar.'
}
if (Test-Path -LiteralPath "$datos\base-a-medias.txt") { Write-Host "`nLa base de datos quedó a medio crear. Se conserva ese aviso por si vuelves a instalar $nombre." }

$quedan = @()
foreach ($ruta in $borrables) {
    # Renombrar falla si algo de dentro está en uso: así no queda a medias.
    $borrar = "$ruta.borrar"
    try { [IO.Directory]::Move($ruta, $borrar) } catch { $quedan += "$ruta (está en uso)"; continue }
    if (-not (Remove-Carpeta $borrar)) { $quedan += $borrar }
}
foreach ($guia in $guias) {
    $ruta, $fecha = $guia -split '\|'
    $carpeta = Split-Path $ruta
    # La guía solo sobra si ya no queda ninguno de sus proyectos.
    if ($descargados | Where-Object { (Split-Path $_) -eq $carpeta -and (Test-Path -LiteralPath $_) }) { continue }
    if ((Test-Path -LiteralPath $ruta) -and "$((Get-Item -LiteralPath $ruta).LastWriteTimeUtc.Ticks)" -eq $fecha) { Remove-Item -LiteralPath $ruta -Force }
}
# Delete sin recursividad: solo quita la carpeta si quedó vacía.
foreach ($carpeta in @($borrables | ForEach-Object { Split-Path $_ } | Select-Object -Unique)) { try { [IO.Directory]::Delete($carpeta) } catch { } }

if (Test-Path -LiteralPath "$datos\registros") { if (-not (Remove-Carpeta "$datos\registros")) { $quedan += "$datos\registros" } }
foreach ($archivo in 'opciones.txt', 'rutas.json', 'descargados.txt') { Remove-Item -LiteralPath (Join-Path $datos $archivo) -Force -ErrorAction SilentlyContinue }
if ($conRespaldos) { if (-not (Remove-Carpeta "$datos\respaldos")) { $quedan += "$datos\respaldos" } }
else { try { [IO.Directory]::Delete("$datos\respaldos") } catch { } } # solo si está vacía
try { [IO.Directory]::Delete($datos) } catch { if (Test-Path -LiteralPath $datos) { $quedan += $datos } }

# Los accesos que abren este lanzador, se llamen como se llamen, y el «Q-Human» de una carpeta que se movió.
$shell = New-Object -ComObject WScript.Shell
foreach ($acceso in Get-ChildItem -LiteralPath ([Environment]::GetFolderPath('Desktop')) -Filter *.lnk -File -ErrorAction SilentlyContinue) {
    $abre = $shell.CreateShortcut($acceso.FullName).TargetPath
    $esNuestro = $abre -eq $exe -or (-not $enGit -and $abre -eq (Join-Path $aqui 'arrancar.cmd')) -or
        ($acceso.Name -eq "$nombre.lnk" -and $abre -match "\\(arrancar\.cmd|$nombre\.exe)$")
    if ($esNuestro) { Remove-Item -LiteralPath $acceso.FullName -Force }
}

# Solo los archivos del lanzador: en su carpeta puede haber otros. desinstalar.cmd se borra solo al terminar.
$propios = if ($enGit) { , $exe } else { $exe, "$aqui\arrancar.cmd", "$aqui\arrancar.ps1", "$aqui\$nombre.ico", "$aqui\desinstalar.ps1" }
foreach ($archivo in $propios) {
    if (Test-Path -LiteralPath $archivo) { try { Remove-Item -LiteralPath $archivo -Force -ErrorAction Stop } catch { $quedan += $archivo } }
}

Write-Host "`nListo."
if ($quedan) { Write-Host 'Se conserva:'; $quedan | ForEach-Object { Write-Host "  $_" } }
if (-not $enGit) { exit 10 }
