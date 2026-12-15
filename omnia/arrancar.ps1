# Arranca la API, la cola, el frontend y, si se piden, las tareas programadas en esta ventana. Ctrl+C o cerrarla los detiene.
# Las direcciones quedan fijas arriba; el historial completo de mensajes, en esa carpeta, en registros.
# Antes revisa el equipo: avisa de los programas que faltan y ofrece preparar lo del proyecto.
# Si un puerto está ocupado, avisa y usa otro libre.
# Las bases solo se leen: OMNIA tiene tablas sin migración, así que no se puede crear ni migrar desde aquí.
# Se abre con arrancar.cmd (doble clic).
# Solo trabaja con los dos proyectos que elige cada persona. Lo suyo (rutas y registros) va en
# %LOCALAPPDATA%\OMNIA, fuera de los repositorios.
# Guardar en UTF-8 con BOM: PowerShell 5.1 lo necesita para las tildes.
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# Estilo: los colores del modo oscuro de OMNIA (S.A.M.I_frontend/DESIGN.md).
$esc = [char]27
function Get-Color([string]$hex, [int]$plano = 38) {
    "$esc[$plano;2;$([Convert]::ToInt32($hex.Substring(0, 2), 16));$([Convert]::ToInt32($hex.Substring(2, 2), 16));$([Convert]::ToInt32($hex.Substring(4, 2), 16))m"
}
$papel = Get-Color '020617' 48; $banda = Get-Color '0f172a' 48; $riel = Get-Color '1e3a5f' 48
$tinta = Get-Color 'e2e8f0'; $tenue = Get-Color '9aa6b8'; $tenueRiel = Get-Color 'b8c7dc'
$verde = Get-Color '4ade80'; $rojo = Get-Color 'fb7185'; $calco = Get-Color '7dd3fc' # calco: solo lo que se puede pulsar
$negrita = "$esc[1m"; $normal = "$esc[22m"
$puertoApi = 8000; $puertoFront = 5173 # si están ocupados se cambian más abajo
$ancho = try { [Console]::WindowWidth } catch { 100 }

# Una linea de fondo a fondo. Los colores que reinicia el propio texto vuelven a los del papel.
function Write-Linea([string]$texto = '', [string]$fondo = $papel) {
    $base = "$fondo$tinta"
    $texto = [regex]::Replace($texto, "$esc\[(?:\d+;)*(?:0|39|49)?m", "`$0$base")
    Write-Host "$base$texto$esc[K$papel`n$esc[0m" -NoNewline # el salto, con fondo: lo toma la fila que entra
}

# Cabecera en las cuatro primeras filas, sin mover el cursor. Los enlaces solo van en azul cuando funcionan.
function Show-Cabecera([string]$estado, [string]$color = $tenueRiel, [bool]$activa = $false) {
    $enlace = if ($activa) { "$calco$esc[4m" } else { $tenueRiel }
    $filas = @(
        ''
        "  $tinta${negrita}OMNIA$normal   ${tenueRiel}Entorno local   $color$estado"
        "  ${tenueRiel}Abrir  ${enlace}http://localhost:$puertoFront$esc[24m    ${tenueRiel}API  ${enlace}http://localhost:$puertoApi$esc[24m$(if ($ancho -ge 80) { "    ${tenueRiel}Ctrl+C detiene" })"
        ''
    )
    $texto = for ($i = 0; $i -lt 4; $i++) { "$esc[$($i + 1);1H$riel$($filas[$i])$esc[K" }
    Write-Host "${esc}7$($texto -join '')$esc[0m${esc}8" -NoNewline
}

# Desde aquí solo se desplaza lo que hay debajo de la cabecera.
function Start-Fija {
    $script:ancho = [Console]::WindowWidth; $script:alto = [Console]::WindowHeight
    Write-Host "$papel$esc[2J$esc[5;${alto}r$esc[6;1H$esc[0m" -NoNewline
}
# ESC[r lleva el cursor al principio: se guarda y se recupera.
function Stop-Fija { Write-Host "${esc}7$esc[r${esc}8" -NoNewline }

# Al terminar, el resto de la ventana vuelve a los colores de PowerShell.
function Reset-Ventana { Write-Host "$esc[0m$esc[J" -NoNewline }

function Write-Problema([string]$titulo, [string[]]$detalle) {
    $Host.UI.RawUI.WindowTitle = "OMNIA - $titulo"
    $script:avisado = $true
    Write-Linea
    Write-Linea "  $rojo$negrita■ $titulo$normal"
    foreach ($renglon in $detalle) { Write-Linea "    $tenue$renglon" }
    Write-Linea
    Reset-Ventana
}

function Test-Libre([int]$puerto) {
    if (Get-NetTCPConnection -State Listen -LocalPort $puerto -ErrorAction SilentlyContinue) { return $false }
    # Windows reserva algunos puertos aunque nadie los use.
    try { $prueba = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), $puerto; $prueba.Start(); $prueba.Stop(); $true } catch { $false }
}

$Host.UI.RawUI.WindowTitle = 'OMNIA - arrancando'
Write-Host "$papel$esc[2J$esc[6;1H$esc[0m" -NoNewline
Show-Cabecera '○ Revisando el equipo'

$aqui = if ($PSScriptRoot) { $PSScriptRoot } else { $env:LANZADOR_RAIZ } # desde el .exe no hay archivo
$propia = Join-Path $env:LOCALAPPDATA 'OMNIA'
$null = New-Item -ItemType Directory -Force (Join-Path $propia 'registros') -ErrorAction SilentlyContinue
# Abierto hasta cerrar la ventana: así desinstalar.cmd sabe que está en uso, también mientras prepara el proyecto.
$enUso = try { [IO.File]::Open((Join-Path $propia 'registros\en-uso'), 'OpenOrCreate', 'ReadWrite', 'ReadWrite') } catch { $null }

# --- Funciones de la revisión y la preparación ---
$faltas = [Collections.ArrayList]@() # lo que tiene que resolver la persona
$tareas = [Collections.ArrayList]@() # lo que se puede preparar desde aquí

function Add-Falta([string]$titulo, [string[]]$detalle) { [void]$faltas.Add(@{ Titulo = $titulo; Detalle = $detalle }) }
function Add-Tarea([string]$nombre, [string]$carpeta, [scriptblock]$hacer) { [void]$tareas.Add(@{ Nombre = $nombre; Carpeta = $carpeta; Hacer = $hacer }) }
# La ruta del .exe o .cmd: por su nombre, PowerShell preferiría el .ps1 de pnpm y Windows suele bloquearlo.
function Get-Programa([string]$nombre) { (Get-Command $nombre -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
function Test-Programa([string]$nombre) { [bool](Get-Programa $nombre) }
function Test-Escritura([string]$carpeta) {
    try { [IO.File]::Create((Join-Path $carpeta '.omnia-prueba'), 1, 'DeleteOnClose').Close(); $true } catch { $false }
}
function Read-Env([string]$clave, [string]$defecto) {
    $archivo = '.env', '.env.example' | ForEach-Object { Join-Path $back $_ } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    $linea = if ($archivo) { Select-String -LiteralPath $archivo -Pattern "^$clave=(.+)$" | Select-Object -First 1 }
    if ($linea) { $linea.Matches[0].Groups[1].Value.Trim().Trim('"') } else { $defecto }
}
function Read-Si([string]$pregunta, [bool]$defecto) {
    Write-Host "$papel$tinta  $pregunta $tenue$(if ($defecto) { '[S/n]' } else { '[s/N]' })$tinta " -NoNewline
    $respuesta = "$(Read-Host)".Trim()
    Write-Host "$esc[0m" -NoNewline
    if ($respuesta) { $respuesta -match '^s' } else { $defecto }
}
# Los «sí» que se guardan, uno por línea; un «no» se vuelve a preguntar. Nunca los que pueden perder datos.
$opciones = Join-Path $propia 'opciones.txt'
function Test-Guardada([string]$opcion) { (Get-Content -LiteralPath $opciones -Encoding UTF8 -ErrorAction SilentlyContinue) -contains $opcion }
function Read-Opcion([string]$opcion, [string]$pregunta, [bool]$defecto) {
    if (Test-Guardada $opcion) { return $true }
    $si = Read-Si $pregunta $defecto
    if ($si) { Add-Content -LiteralPath $opciones $opcion -Encoding UTF8 }
    $si
}
# La salida de composer, pnpm y artisan se ve tal cual.
function Invoke-Tarea([string]$nombre, [string]$carpeta, [scriptblock]$hacer) {
    Write-Linea
    Write-Linea "  $tenue$nombre…"
    Reset-Ventana
    Push-Location -LiteralPath $carpeta -ErrorAction Stop
    try { $global:LASTEXITCODE = 0; & $hacer | Out-Host; $bien = $? -and $LASTEXITCODE -eq 0 } catch { Write-Host $_; $bien = $false } finally { Pop-Location }
    if (-not $bien) { Write-Problema "No se pudo: $nombre" 'El motivo está en los mensajes de arriba.', 'Corrígelo y vuelve a abrir OMNIA.' }
    $bien
}

# --- Rutas de los proyectos ---
# Cada carpeta tiene que ser el proyecto de OMNIA, se llame como se llame.
$proyectos = [ordered]@{
    back  = @{ Carpeta = 'royal_back'; Url = 'https://github.com/johaoRamirezRoyal/royal_back.git'; Nombre = 'de la API (royal_back)'; Es = { param($r) (Test-Path -LiteralPath "$r\artisan") -and (Test-Path -LiteralPath "$r\app\Console\Commands\MigrarColegiosCommand.php") } }
    front = @{ Carpeta = 'S.A.M.I_frontend'; Url = 'https://github.com/Jhoni-dev/frontend-New_S.A.M.I.git'; Nombre = 'del frontend (S.A.M.I_frontend)'; Es = { param($r) (Test-Path -LiteralPath "$r\package.json") -and [bool](Select-String -LiteralPath "$r\package.json" -Pattern '"name":\s*"s-a-m-i-frontend"' -ErrorAction SilentlyContinue) } }
}
# La carpeta misma o una de las que contiene.
function Find-Proyecto([string]$clave, [string]$ruta) {
    if (-not $ruta -or -not (Test-Path -LiteralPath $ruta -PathType Container)) { return }
    @($ruta) + @(Get-ChildItem -LiteralPath $ruta -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName) |
        Where-Object { & $proyectos[$clave].Es $_ } | Select-Object -First 1
}
function Select-Carpeta([string]$titulo, [string]$inicial, [bool]$nueva = $false) {
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $encima = New-Object Windows.Forms.Form -Property @{ TopMost = $true } # sin esto puede salir detrás de la consola
        $dialogo = New-Object Windows.Forms.FolderBrowserDialog -Property @{ Description = $titulo; SelectedPath = $inicial; ShowNewFolderButton = $nueva }
        if ($dialogo.ShowDialog($encima) -eq 'OK') { $dialogo.SelectedPath }
    }
    catch {
        Write-Host "$papel$tinta  Escribe o pega la ruta $tenue(vacío cancela)$tinta " -NoNewline
        "$(Read-Host)".Trim().Trim('"')
    }
}
# Manual: las dos carpetas que ya tiene la persona, o nada si se cancela.
function Select-Rutas($actuales) {
    $elegidas = @{}
    foreach ($clave in $proyectos.Keys) {
        $nombre = $proyectos[$clave].Nombre
        # Se propone la actual o la que esté junto al programa o junto al otro proyecto.
        $cerca = @($actuales.$clave, $aqui, (Split-Path $aqui)) + @(if ($elegidas.back) { Split-Path $elegidas.back })
        $inicial = $cerca | ForEach-Object { Find-Proyecto $clave $_ } | Select-Object -First 1
        while ($true) {
            Write-Linea "  ${tenue}Elige la carpeta $nombre…"
            $ruta = Select-Carpeta "Elige la carpeta $nombre" "$inicial"
            if (-not $ruta) { return }
            $encontrada = Find-Proyecto $clave $ruta
            if ($encontrada) { break }
            Write-Linea "  $rojo■ ${tinta}No es la carpeta ${nombre}: $ruta"
        }
        $elegidas[$clave] = $encontrada
    }
    $elegidas
}

# Guía para agentes de IA de la carpeta que reúne los dos repositorios.
$textoAgents = @'
# OMNIA — espacio de trabajo (backend + frontend)

Esta carpeta no es un repositorio: agrupa dos repos git independientes. El contexto de cada uno
vive en su `AGENTS.md`; léelo antes de trabajar en él y no lo dupliques aquí:

- [`royal_back/AGENTS.md`](royal_back/AGENTS.md)
- [`S.A.M.I_frontend/AGENTS.md`](S.A.M.I_frontend/AGENTS.md)

| Carpeta            | Stack                                          | Comandos de verificación   |
|--------------------|------------------------------------------------|----------------------------|
| `royal_back`       | Laravel 12, JWT, MariaDB (una base por colegio) | `composer run test`        |
| `S.A.M.I_frontend` | React 19 + TypeScript + Vite, pnpm             | `pnpm lint`, `pnpm build`  |

## Reglas del espacio de trabajo

- **No agregues tu «Co-Authored-By»** ni ninguna otra firma de IA en los commits ni en los pull requests.
- Ejecuta cada comando dentro de su carpeta; git y los commits van por repo.
- Cada push a `main` del frontend despliega a producción. En el backend despliega la rama `produccion`:
  se fusiona `main` en ella solo cuando se pida.
- Si un cambio cruza la API, lee el `docs/contexto/` del tema en los dos repos.
- Los repos son carpetas hermanas: donde sus docs digan `../../royal_back` o
  `../frontend-New_S.A.M.I/S.A.M.I_frontend`, es `../royal_back` y `../S.A.M.I_frontend`.
- `pnpm build:documentos` (frontend) escribe `render.cjs` en `../royal_back/resources/documentos`:
  ese archivo se confirma en el repo del backend.
- Para probar juntos, abre el `arrancar.cmd` del lanzador: API en `http://localhost:8000` y frontend en
  `http://localhost:5173`.
'@
$textoClaude = @'
@AGENTS.md

## Backend

@royal_back/CLAUDE.md

## Frontend

@S.A.M.I_frontend/CLAUDE.md
'@

# Automática: descarga los dos repositorios en una carpeta «OMNIA». Si se interrumpe, al repetir sigue donde iba.
$descargados = Join-Path $propia 'descargados.txt' # lo que puede borrar desinstalar.ps1
function Install-Proyectos {
    if (-not (Test-Programa git)) {
        Write-Problema 'Falta Git' 'Hace falta para descargar los proyectos: git-scm.com/download/win', 'Instálalo y vuelve a abrir OMNIA.'
        return
    }
    while ($true) {
        Write-Linea "  ${tenue}Elige dónde crear la carpeta «OMNIA»…"
        $padre = Select-Carpeta 'Elige dónde crear la carpeta «OMNIA», con los dos proyectos dentro' $env:USERPROFILE $true
        if (-not $padre) { return }
        # Al reintentar es fácil elegir la propia carpeta OMNIA: no se crea otra dentro.
        $destino = if ((Split-Path $padre -Leaf) -eq 'OMNIA') { $padre } else { Join-Path $padre 'OMNIA' }
        if ($env:OneDrive -and "$padre\".StartsWith("$env:OneDrive\", [StringComparison]::OrdinalIgnoreCase)) {
            Write-Linea "  $rojo■ ${tinta}Está en OneDrive, que intentaría sincronizar miles de archivos. Elige otra."
            continue
        }
        try { $null = [IO.Directory]::CreateDirectory($destino) } catch { }
        if (Test-Escritura $destino) { break }
        Write-Linea "  $rojo■ ${tinta}No puedes escribir en ${padre}. Elige otra."
    }
    $descargadas = @{}
    foreach ($clave in $proyectos.Keys) {
        $repo = $proyectos[$clave]
        $final = Join-Path $destino $repo.Carpeta
        $descargadas[$clave] = $final
        if (& $repo.Es $final) { Write-Linea "  $verde● $tenue$($repo.Carpeta) ya estaba descargado"; continue }
        if (Test-Path -LiteralPath $final) {
            Write-Problema "Ya hay una carpeta $($repo.Carpeta) que no es el proyecto" $final, 'Muévela o elige otro sitio.'
            return
        }
        $parcial = "$final.descargando"
        if (Test-Path -LiteralPath $parcial) { Remove-Item -LiteralPath $parcial -Recurse -Force }
        if (-not (Invoke-Tarea "Descargar $($repo.Carpeta)" $destino { git clone --progress $repo.Url $parcial })) {
            Write-Linea "    ${tenue}Los repositorios son privados: tu cuenta de GitHub necesita permiso en"
            Write-Linea "    $tenue$($repo.Url)"
            Reset-Ventana
            return
        }
        [IO.Directory]::Move($parcial, $final)
        Add-Content -LiteralPath $descargados $final -Encoding UTF8
    }
    # CLAUDE.md solo si la persona usa Claude Code. Lo que ya exista se respeta.
    $textos = @{ 'AGENTS.md' = $textoAgents }
    if ((Get-Command claude -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath "$env:USERPROFILE\.claude")) { $textos['CLAUDE.md'] = $textoClaude }
    foreach ($archivo in $textos.Keys) {
        $ruta = Join-Path $destino $archivo
        if (Test-Path -LiteralPath $ruta) { continue }
        [IO.File]::WriteAllText($ruta, $textos[$archivo].Trim() + "`n")
        Add-Content -LiteralPath $descargados "$ruta|$((Get-Item -LiteralPath $ruta).LastWriteTimeUtc.Ticks)" -Encoding UTF8
    }
    $descargadas
}

# Pregunta cómo instalarlo y guarda las rutas. Nada si se cancela.
function Select-Instalacion($actuales) {
    Write-Linea
    Write-Linea "  ${negrita}¿Cómo quieres preparar OMNIA?$normal"
    Write-Linea "    ${negrita}A$normal  Automática  ${tenue}descarga los dos proyectos en una carpeta y lo prepara todo"
    Write-Linea "    ${negrita}M$normal  Manual      ${tenue}eliges las carpetas de los proyectos que ya tienes"
    Write-Linea
    do {
        Write-Host "$papel$tinta  Escribe A o M $tenue(X cancela)$tinta " -NoNewline
        $modo = "$(Read-Host)".Trim()
        if ($modo -match '^x') { return }
    } until ($modo -match '^[am]')
    $automatica = $modo -match '^a'
    $elegidas = if ($automatica) { Install-Proyectos } else { Select-Rutas $actuales }
    if (-not $elegidas) { return }
    $elegidas | ConvertTo-Json | Set-Content -LiteralPath $archivoRutas -Encoding UTF8
    $elegidas.automatica = $automatica
    $elegidas.anterior = $actuales
    $elegidas
}

$archivoRutas = Join-Path $propia 'rutas.json'
$rutas = try { Get-Content -LiteralPath $archivoRutas -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { $null }
$validas = $rutas -and @($proyectos.Keys | Where-Object { $rutas.$_ -and (& $proyectos[$_].Es $rutas.$_) }).Count -eq 2
if ($validas) {
    Write-Linea "  ${tenue}API       $tinta$($rutas.back)"
    Write-Linea "  ${tenue}Frontend  $tinta$($rutas.front)"
    Write-Linea "  ${tenue}Pulsa C para cambiarlas o instalar otra copia, o Intro para seguir (sigue solo en 4 s)"
    if (Test-Path -LiteralPath $opciones) { Write-Linea "  ${tenue}Respuestas guardadas: $tinta$((Get-Content -LiteralPath $opciones -Encoding UTF8) -join ', ')$tenue. Pulsa O para que las pregunte de nuevo" }
    $tecla = try {
        $fin = (Get-Date).AddSeconds(4)
        while (-not [Console]::KeyAvailable -and (Get-Date) -lt $fin) { Start-Sleep -Milliseconds 100 }
        if ([Console]::KeyAvailable) { [Console]::ReadKey($true).Key }
    } catch { $null }
    if ($tecla -eq 'O') { Remove-Item -LiteralPath $opciones -ErrorAction SilentlyContinue }
    if ($tecla -eq 'C') {
        $nuevas = Select-Instalacion $rutas
        if ($nuevas) { $rutas = $nuevas } else { Write-Linea "  ${tenue}Se siguen usando las de antes." }
    }
}
else {
    if ($rutas) { Write-Linea "  $rojo■ ${tinta}Las carpetas guardadas ya no están donde estaban." }
    $rutas = Select-Instalacion $rutas
    if (-not $rutas) {
        if (-not $avisado) { Write-Problema 'Sin carpetas elegidas' 'OMNIA necesita saber dónde están los dos proyectos. Vuelve a abrirlo para elegirlas.' }
        return
    }
}
$back = $rutas.back; $front = $rutas.front
$automatica = [bool]$rutas.automatica # lo del proyecto se prepara sin preguntar

# Las respuestas guardadas eran para las otras carpetas. Solo al elegirlas $rutas es una hashtable.
if ($rutas -is [hashtable]) { Remove-Item -LiteralPath $opciones -ErrorAction SilentlyContinue }

# Se ofrece si no hay, o si el que hay abre algo que ya no existe (se movió la carpeta).
$acceso = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'OMNIA.lnk'))
if (-not $acceso.TargetPath -or -not (Test-Path -LiteralPath $acceso.TargetPath)) {
    Write-Linea
    if (Read-Si '¿Creo un acceso directo en el escritorio?' $false) {
        try {
            $acceso.TargetPath = if ($PSScriptRoot) { Join-Path $aqui 'arrancar.cmd' } else { $env:LANZADOR_EXE }
            $acceso.WorkingDirectory = $aqui
            $icono = Join-Path $aqui 'OMNIA.ico'
            if (Test-Path -LiteralPath $icono) { $acceso.IconLocation = $icono }
            $acceso.Save()
            Write-Linea "  $verde● ${tenue}Acceso directo «OMNIA» creado en el escritorio"
        }
        catch { Write-Linea "  $rojo■ ${tinta}No se pudo crear el acceso directo: $($_.Exception.Message)" }
    }
}

# --- Revisión del equipo ---
# Una variable de Windows se impone al .env: la de otro proyecto (DB_DATABASE, APP_ENV…) apuntaría a su base.
# Se quitan solo para esta ventana.
Get-ChildItem -LiteralPath $back, $front -Filter '.env*' -File -Force | Select-String -Pattern '^\s*([A-Z][A-Z0-9_]*)\s*=' |
    ForEach-Object { Remove-Item "Env:$($_.Matches[0].Groups[1].Value)" -ErrorAction SilentlyContinue }

$version = @{}
if (-not (Test-Programa php)) {
    Add-Falta 'Falta PHP 8.2 o superior' 'Instala XAMPP (apachefriends.org) y añade C:\xampp\php a la variable PATH.'
}
else {
    Push-Location -LiteralPath $back
    # Por la entrada estándar: así PowerShell no altera las comillas.
    $json = @'
<?php
$leer = fn ($ruta) => is_file($ruta) ? json_decode(file_get_contents($ruta), true) : [];
$versiones = fn ($paquetes) => array_column($paquetes, 'version', 'name');
$lock = $leer('composer.lock');
$instalado = $leer('vendor/composer/installed.json');
$composer = $leer('composer.json');
$huella = array_intersect_key($composer, array_flip(['name', 'version', 'require', 'require-dev', 'conflict', 'replace', 'provide', 'minimum-stability', 'prefer-stable', 'repositories', 'extra']));
if (isset($composer['config']['platform'])) {
    $huella['config']['platform'] = $composer['config']['platform'];
}
ksort($huella);
$pedidas = ['curl', 'dom', 'fileinfo', 'gd', 'iconv', 'mbstring', 'openssl', 'pdo_mysql', 'simplexml', 'tokenizer', 'xmlreader', 'xmlwriter', 'zip', 'zlib'];
echo json_encode([
    'version' => PHP_VERSION,
    'sirve' => PHP_VERSION_ID >= 80200,
    'ini' => php_ini_loaded_file() ?: 'php.ini',
    'faltan' => implode(', ', array_filter($pedidas, fn ($e) => ! extension_loaded($e))),
    'lockViejo' => $lock && ($lock['content-hash'] ?? '') !== md5(json_encode($huella)),
    'vendor' => is_file('vendor/autoload.php') && ! array_diff_assoc($versiones(array_merge($lock['packages'] ?? [], $lock['packages-dev'] ?? [])), $versiones($instalado['packages'] ?? [])),
]);
'@ | php 2>$null | Select-Object -Last 1
    Pop-Location
    $php = try { $json | ConvertFrom-Json } catch { $null }
    if (-not $php) { $php = [pscustomobject]@{ version = "$(php -r 'echo PHP_VERSION;' 2>$null | Select-Object -Last 1)"; sirve = $false; faltan = ''; vendor = $true } }
    $version.PHP = $php.version
    if (-not $php.sirve -and $php.version -match '^(8\.[2-9]|8\.\d\d|9)') { Add-Falta 'PHP no pudo revisar el proyecto' "Tienes PHP $($php.version). Ejecuta «php -v» en una terminal para ver el error." }
    elseif (-not $php.sirve) { Add-Falta 'PHP es demasiado antiguo' "Tienes PHP $($php.version) y hace falta 8.2 o superior. Actualiza XAMPP." }
    if ($php.faltan) { Add-Falta "Faltan extensiones de PHP: $($php.faltan)" "Quita el «;» de su línea «extension=…» en $($php.ini)" }
    if (-not $php.vendor -or $php.lockViejo) {
        # royal_back no versiona composer.lock: si composer.json cambió después (la huella es la de Composer), «install» falla.
        $orden = if ($php.lockViejo) { 'update' } else { 'install' }
        # Sin scripts: boost:update cambia archivos del repositorio o falla. Al borrar la lista de paquetes, Laravel la rehace.
        if (Test-Programa composer) { Add-Tarea "Instalar las dependencias de la API (composer $orden)" $back { & (Get-Programa composer) $orden --no-scripts; Remove-Item bootstrap\cache\packages.php, bootstrap\cache\services.php -ErrorAction SilentlyContinue } }
        else { Add-Falta 'Falta Composer' 'Hace falta para instalar las dependencias de la API: getcomposer.org/download' }
    }
}

if (-not (Test-Programa node)) {
    Add-Falta 'Falta Node.js' 'Instala la versión LTS: nodejs.org'
}
else {
    $version.Node = "$(node -v)".TrimStart('v')
    $n = [version]($version.Node -replace '-.*')
    if (-not (($n.Major -eq 20 -and $n.Minor -ge 19) -or $n -ge [version]'22.12')) {
        Add-Falta 'Node.js es demasiado antiguo' "Tienes $($version.Node) y hace falta 20.19, o 22.12 o superior: nodejs.org"
    }
    # pnpm guarda una copia del lock con lo que instaló.
    $locks = 'pnpm-lock.yaml', 'node_modules\.pnpm\lock.yaml' | ForEach-Object { $f = Join-Path $front $_; if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f) -replace "`r" } }
    if (@($locks).Count -lt 2 -or $locks[0] -cne $locks[1]) {
        if (Test-Programa pnpm) { Add-Tarea 'Instalar las dependencias del frontend (pnpm install)' $front { & (Get-Programa pnpm) install --frozen-lockfile } }
        else { Add-Falta 'Falta pnpm' 'Hace falta para instalar las dependencias del frontend. Ejecuta: npm install -g pnpm' }
    }
}

$bdServidor = Read-Env DB_HOST '127.0.0.1'; $bdPuerto = Read-Env DB_PORT '3306'
$tcp = New-Object Net.Sockets.TcpClient
$bdResponde = try { $tcp.ConnectAsync($bdServidor, [int]$bdPuerto).Wait(3000) } catch { $false } finally { $tcp.Close() }
if (-not $bdResponde) {
    if ((Test-Path "$env:SystemDrive\xampp\mysql\bin\mysqld.exe") -or (Test-Programa mysqld) -or (Get-Service *mariadb*, *mysql* -ErrorAction SilentlyContinue)) {
        Add-Falta 'MariaDB está apagada' "No responde en $bdServidor`:$bdPuerto. Enciéndela en XAMPP."
    }
    else { Add-Falta 'Falta MariaDB' 'Instala XAMPP (apachefriends.org) y enciende MySQL en su panel.' }
}

foreach ($carpeta in $back, $front, $propia) {
    $prueba = if ($carpeta -eq $back) { Join-Path $back 'storage' } else { $carpeta }
    if (-not (Test-Escritura $prueba)) {
        Add-Falta "Tu usuario no puede escribir en $(Split-Path $carpeta -Leaf)" 'En una terminal de administrador, ejecuta:', "icacls `"$carpeta`" /grant `"$env:USERNAME`:(OI)(CI)M`""
    }
}

# Una segunda copia comparte las bases con la primera: necesita su misma APP_KEY para leer lo cifrado.
$claveNueva = $false
foreach ($clave in 'back', 'front') {
    $carpeta = $rutas.$clave
    if (Test-Path -LiteralPath (Join-Path $carpeta '.env')) { continue }
    $cual = if ($clave -eq 'back') { 'de la API' } else { 'del frontend' }
    $otro = if ($rutas.anterior.$clave) { Join-Path $rutas.anterior.$clave '.env' }
    if ($otro -and (Test-Path -LiteralPath $otro)) {
        Add-Tarea "Copiar la configuración $cual de tu otra copia (.env)" $carpeta ({ Copy-Item -LiteralPath $otro .env -ErrorAction Stop }.GetNewClosure())
        if ($clave -eq 'back') { $envCopiado = $true }
    }
    elseif ($clave -eq 'front') { Add-Tarea 'Crear la configuración del frontend (.env, desde .env.example)' $front { Copy-Item .env.example .env -ErrorAction Stop } }
    else {
        # .env.example guarda sesión, caché y cola en tablas (sessions, cache, jobs) que las bases de OMNIA no tienen.
        Add-Tarea 'Crear la configuración de la API (.env, desde .env.example)' $back {
            $texto = [IO.File]::ReadAllText("$back\.env.example") -replace '(?m)^(SESSION_DRIVER|CACHE_STORE)=\w+', '$1=file' -replace '(?m)^QUEUE_CONNECTION=\w+', 'QUEUE_CONNECTION=sync'
            [IO.File]::WriteAllText("$back\.env", $texto) # sin BOM: Laravel no leería la primera línea
        }
    }
}
if (-not $envCopiado) {
    if (-not (Read-Env APP_KEY '')) {
        $claveNueva = $true
        Add-Tarea 'Crear la clave de cifrado (APP_KEY)' $back { php artisan key:generate }
    }
    if (-not (Read-Env JWT_SECRET '')) { Add-Tarea 'Crear la clave de las sesiones (JWT_SECRET)' $back { php artisan jwt:secret --force } }
}

if ($faltas) {
    foreach ($f in $faltas) { Write-Problema $f.Titulo $f.Detalle }
    Write-Linea "  ${tenue}Resuélvelo y vuelve a abrir OMNIA."
    Write-Linea
    $Host.UI.RawUI.WindowTitle = "OMNIA - faltan requisitos ($($faltas.Count))"
    Reset-Ventana
    return
}
# Otra ventana de OMNIA con este mismo proyecto: abrir otra duplica la cola y las tareas.
$abierto = Get-CimInstance Win32_Process -Filter "Name='php.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match ' -S ' -and $_.CommandLine.IndexOf("$back\", [StringComparison]::OrdinalIgnoreCase) -ge 0 }
if ($abierto) {
    Write-Linea
    Write-Linea "  ${negrita}OMNIA ya está abierto en otra ventana$normal"
    Write-Linea "    ${tenue}Otra copia usaría las mismas bases de datos y otros puertos."
    Write-Linea
    if (-not (Read-Si '¿Abro otra copia?' $false)) {
        Write-Problema 'No se abrió otra copia' 'Sigue con la ventana que ya tienes, o ciérrala y vuelve a abrir OMNIA.'
        return
    }
}

# En Windows, artisan serve no falla con el puerto ocupado: hay que comprobarlo antes.
$avisos = @()
foreach ($servicio in 'API', 'front') {
    $puerto = if ($servicio -eq 'API') { $puertoApi } else { $puertoFront }
    if (Test-Libre $puerto) { continue }
    # El frontend, solo en los que acepta la API (royal_back/config/cors.php).
    $otros = if ($servicio -eq 'API') { 8001..8050 } else { 5174, 3000, 4000 }
    $libre = $otros | Where-Object { Test-Libre $_ } | Select-Object -First 1
    if (-not $libre) {
        Write-Problema "El puerto $puerto está ocupado" "Tampoco está libre ninguno de los otros que puede usar: $(if ($servicio -eq 'API') { '8001 a 8050' } else { $otros -join ', ' })."
        return
    }
    $dueno = Get-NetTCPConnection -State Listen -LocalPort $puerto -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).Name }
    $avisos += "Puerto $puerto ocupado$(if ($dueno) { " por $dueno" }): $servicio usa el $libre"
    if ($servicio -eq 'API') { $puertoApi = $libre } else { $puertoFront = $libre }
}
# Con otros puertos, los enlaces de los correos necesitan saberlos. Van por el entorno, sin tocar .env;
# artisan serve solo los respeta con --no-reload (los cambios de .env piden reiniciar).
$entornoApi = @{}; $sinRecarga = ''
if ($avisos) {
    $entornoApi = @{ APP_URL = "http://localhost:$puertoApi"; FRONTEND_URL = "http://localhost:$puertoFront" }
    $sinRecarga = ' --no-reload'
    if ($puertoApi -ne 8000) { $avisos += 'Entrar con Google no funciona con la API en otro puerto: Google solo conoce el 8000' }
}

if ($tareas) {
    Write-Linea
    Write-Linea "  ${negrita}Falta preparar el proyecto en este equipo$normal"
    foreach ($t in $tareas) { Write-Linea "    $tenue○ $tinta$($t.Nombre)" }
    Write-Linea
    # Un «sí» guardado no vale para composer update, que puede subir otros paquetes.
    $preparar = if ($automatica) { $true }
    elseif ($orden -eq 'update') { Read-Si '¿Lo preparo ahora? «composer update» puede subir también otros paquetes.' $true }
    else { Read-Opcion 'preparar el proyecto' '¿Lo preparo ahora? Puede descargar paquetes de internet.' $true }
    if (-not $preparar) {
        Write-Problema 'Sin preparar' 'OMNIA no puede arrancar sin eso. Vuelve a abrir OMNIA cuando quieras.'
        return
    }
    foreach ($t in $tareas) { if (-not (Invoke-Tarea $t.Nombre $t.Carpeta $t.Hacer)) { return } }
}

# --- Bases de datos: una por colegio y la de administración. Solo lectura ---
Write-Linea "  ${tenue}Revisando las bases de datos…"
Reset-Ventana
Push-Location -LiteralPath $back
$salida = @'
<?php
require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$archivos = array_map(fn ($ruta) => basename($ruta, '.php'), glob('database/migrations/*.php'));
$bases = [];
foreach ([...App\Services\AdminManagement\BasesDatosService::connectionsConUsuarios(), 'admin_management'] as $conexion) {
    $db = Illuminate\Support\Facades\DB::connection($conexion);
    $base = ['conexion' => $conexion, 'nombre' => $db->getDatabaseName(), 'servidor' => $db->getConfig('host'), 'error' => '', 'omnia' => false, 'pendientes' => 0];
    try {
        $tablas = $db->getSchemaBuilder();
        $base['omnia'] = $tablas->hasTable($conexion === 'admin_management' ? 'marcas' : 'cron_opciones');
        if ($base['omnia'] && $conexion !== 'admin_management') {
            $aplicadas = $tablas->hasTable('migrations') ? $db->table('migrations')->pluck('migration')->all() : [];
            $base['pendientes'] = count(array_diff($archivos, $aplicadas));
        }
    } catch (Throwable $e) {
        $base['error'] = $e->getMessage();
    }
    $bases[] = $base;
}
echo PHP_EOL, json_encode(['entorno' => app()->environment(), 'bases' => $bases], JSON_INVALID_UTF8_SUBSTITUTE);
'@ | php 2>&1 | ForEach-Object { "$_" }
Pop-Location
$revision = try { @($salida)[-1] | ConvertFrom-Json } catch { $null }
if (-not $revision.bases) {
    $salida | Out-Host
    Write-Problema 'No se pudo revisar la base de datos' 'El motivo está en los mensajes de arriba.'
    return
}
$principal = $revision.bases[0]
if ($principal.error -match '\[1045\]') {
    Write-Problema 'MariaDB rechaza el usuario o la contraseña' "Corrige DB_USERNAME y DB_PASSWORD en $back\.env."
    return
}
if ($principal.error -and $principal.error -notmatch '\[1049\]') {
    Write-Problema 'No se pudo revisar la base de datos' $principal.error
    return
}
if (-not $principal.omnia) {
    Write-Problema "La base «$($principal.nombre)» $(if ($principal.error) { 'no existe' } else { 'no tiene las tablas de OMNIA' })" @(
        'No se puede crear desde aquí: tiene tablas antiguas que no están en las migraciones.'
        'Pide al equipo un respaldo (.sql) e impórtalo en MariaDB, en una base nueva.'
        "Escribe el nombre de esa base en DB_DATABASE, en $back\.env, y vuelve a abrir OMNIA."
    )
    return
}
$notas = @()
if ($claveNueva) { $notas += 'Esta copia tiene una clave nueva (APP_KEY): no podrá leer lo que se cifró con otra' }
foreach ($base in $revision.bases) {
    if ($base.error -or -not $base.omnia) { $notas += "Falta la base «$($base.nombre)» ($($base.conexion)): lo que depende de ella no funciona en este equipo" }
    elseif ($base.pendientes) { $notas += "«$($base.nombre)»: $($base.pendientes) sin aplicar. Revísalas con: php artisan migrate:status --database=$($base.conexion)" }
}
# En una base compartida, la cola y las tareas harían aquí el trabajo de producción (correos, cierres). Lo comprueba probar.ps1.
function Test-BdPropia($revision) {
    $revision.entorno -eq 'local' -and -not ($revision.bases | Where-Object { $_.servidor -notin '127.0.0.1', 'localhost', '::1' })
}
$bdPropia = Test-BdPropia $revision
# El «sí» vale solo para estas bases: con otras, quizá un respaldo de producción, se pregunta de nuevo.
$opcionTareas = "tareas programadas con $(($revision.bases | Where-Object omnia | ForEach-Object nombre) -join ' + ')"
if (-not $bdPropia) { $notas += 'Sin cola ni tareas programadas: alguna base es de otro servidor o APP_ENV no es local' }
elseif (Test-Guardada $opcionTareas) {
    $conTareas = $true
    $notas += 'Tareas programadas en marcha por tu respuesta guardada. Para quitarlas, pulsa O al abrir'
}
else {
    # Aun con las bases aquí, un respaldo de producción lleva a las terminales y a los correos de verdad.
    Write-Linea
    Write-Linea "  ${negrita}Las tareas programadas pueden actuar fuera de este equipo$normal"
    Write-Linea "    ${tenue}Corrigen el reloj de las terminales de asistencia y envían correos, si la base y el .env son los reales."
    Write-Linea
    $conTareas = Read-Opcion $opcionTareas '¿Las arranco también?' $false
    if (-not $conTareas) { $notas += 'Sin tareas programadas' }
}

# Con los dos proyectos en la misma carpeta se abre esa, que tiene la guía para agentes; si no, las dos.
if ($editor = Get-Programa code) {
    Write-Linea
    if (Read-Si '¿Abro el código en Visual Studio Code?' $false) {
        $carpetas = if ((Split-Path $back) -eq (Split-Path $front)) { Split-Path $back } else { $back, $front }
        & $editor $carpetas 2>&1 | Out-Null
        if ($LASTEXITCODE) { $notas += 'No se pudo abrir Visual Studio Code' }
    }
}

# La salida de todos se lee aquí para ponerle la etiqueta de su servicio.
$servicios = [ordered]@{}
$lecturas = [Collections.ArrayList]@()
$listos = @{}
$renglon = 0
$ultimas = New-Object Collections.Generic.Queue[object] # para repintar si cambia el tamaño de la ventana
$archivoLog = Join-Path $propia "registros\$(if ($puertoApi -eq 8000) { 'arrancar.log' } else { "arrancar-$puertoApi.log" })"
$registro = try { New-Object IO.StreamWriter $archivoLog } catch { $null }
if ($registro) { $registro.AutoFlush = $true }

function Start-Servicio($nombre, $color, $listo, $carpeta, $programa, $argumentos, $entorno = @{}) {
    $info = New-Object Diagnostics.ProcessStartInfo $programa, $argumentos
    $info.WorkingDirectory = $carpeta
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    foreach ($clave in $entorno.Keys) { $info.EnvironmentVariables[$clave] = $entorno[$clave] }
    $proceso = [Diagnostics.Process]::Start($info)
    $servicios[$nombre] = $proceso
    foreach ($lector in $proceso.StandardOutput, $proceso.StandardError) {
        [void]$lecturas.Add(@{
                Nombre = $nombre; Etiqueta = "$(Get-Color $color)$negrita$("[$nombre]".PadRight(9))$normal$tinta"
                Listo = $listo; Lector = $lector; Tarea = $lector.ReadLineAsync()
            })
    }
}

function Show-Salida {
    foreach ($l in $lecturas) {
        while ($l.Tarea -and $l.Tarea.IsCompleted) {
            $linea = $l.Tarea.Result
            $l.Tarea = if ($null -ne $linea) { $l.Lector.ReadLineAsync() } # null: el servicio cerró su salida
            $texto = ($linea -replace "$esc\[[0-9;]*m").Trim()
            if (-not $texto) { continue }
            # Bandas de tres renglones, como las tablas de la aplicación.
            $fila = @("  $($l.Etiqueta)$($linea.TrimEnd())", $(if ([Math]::Floor($script:renglon++ / 3) % 2) { $banda } else { $papel }))
            Write-Linea @fila
            $ultimas.Enqueue($fila)
            if ($ultimas.Count -gt 100) { [void]$ultimas.Dequeue() }
            if ($registro) { $registro.WriteLine("$(Get-Date -Format 'HH:mm:ss') [$($l.Nombre)] $texto") }
            if ($texto -match $l.Listo -and -not $listos[$l.Nombre]) {
                $listos[$l.Nombre] = $true
                if ($listos.Count -eq $servicios.Count) { Show-EnMarcha }
            }
        }
    }
}

# Cuando todos han dicho que están listos, no antes.
function Show-EnMarcha {
    $Host.UI.RawUI.WindowTitle = 'OMNIA - en marcha'
    Show-Cabecera '● En marcha' $verde $true
}

$caidos = @()
try {
    Start-Fija
    Show-Cabecera '○ Arrancando'
    Write-Linea "  $verde● ${tenue}Equipo listo: PHP $($version.PHP), Node $($version.Node) y MariaDB"
    foreach ($aviso in $notas + $avisos) { Write-Linea "  $(Get-Color 'f0b45a')○ $tinta$aviso" }
    if ($registro) { Write-Linea "  ${tenue}El historial completo de mensajes queda en %LOCALAPPDATA%\OMNIA\registros" }
    Write-Linea

    # --ansi y FORCE_COLOR: sin ellos no hay colores, porque la salida ya no va directa a la ventana.
    # COLUMNS: Laravel rellena con puntos hasta ese ancho; se descuentan el margen y la etiqueta.
    $entornoApi.COLUMNS = "$([Math]::Max(40, $ancho - 13))"
    Start-Servicio 'API' '7fb2f0' 'Server running' $back php "artisan serve --port=$puertoApi --ansi$sinRecarga" $entornoApi
    if ($bdPropia) {
        Start-Servicio 'cola' 'b3abf2' 'Processing jobs' $back php 'artisan queue:listen --tries=1 --queue=emails,default --ansi' $entornoApi
        if ($conTareas) { Start-Servicio 'tareas' 'f0a6ca' 'Running scheduled tasks' $back php 'artisan schedule:work --ansi' $entornoApi }
    }
    # Vite directo y no con pnpm: su .cmd pregunta si terminar el lote al pulsar Ctrl+C.
    Start-Servicio 'front' '5cc4a0' 'ready in' $front node "node_modules/vite/bin/vite.js --port $puertoFront --strictPort --clearScreen false" @{
        VITE_API_URL = "http://localhost:$puertoApi"; FORCE_COLOR = '1'
    }

    while (-not ($caidos = @($servicios.Keys | Where-Object { $servicios[$_].HasExited }))) {
        if ([Console]::WindowWidth -ne $ancho -or [Console]::WindowHeight -ne $alto) {
            Start-Fija
            if ($listos.Count -eq $servicios.Count) { Show-EnMarcha } else { Show-Cabecera '○ Arrancando' }
            foreach ($fila in $ultimas) { Write-Linea @fila }
        }
        Show-Salida
        Start-Sleep -Milliseconds 200
    }
    Start-Sleep -Milliseconds 500
    Show-Salida # el error por el que se cayó
}
finally {
    foreach ($p in $servicios.Values) { if (-not $p.HasExited) { taskkill /T /F /PID $p.Id 2>&1 | Out-Null } }
    if ($registro) { $registro.Close() }
    Show-Cabecera $(if ($caidos) { '■ Detenido por un error' } else { '○ Detenido' }) $(if ($caidos) { $rojo } else { $tenueRiel })
    Stop-Fija
    if ($caidos) {
        Write-Problema "Se detuvo: $($caidos -join ', ')" 'Se cerraron también los demás.', "Busca el motivo en los mensajes de arriba o en $archivoLog."
    }
    else {
        $Host.UI.RawUI.WindowTitle = 'OMNIA - detenido'
        Write-Linea
        Write-Linea "  $tenue○ Detenido. Abre OMNIA para volver a empezar."
        Write-Linea
        Reset-Ventana
    }
}
