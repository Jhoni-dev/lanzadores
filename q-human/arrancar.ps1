# Arranca la API, la cola y el frontend en esta ventana. Ctrl+C o cerrarla detiene los tres.
# Las direcciones quedan fijas arriba; el historial completo de mensajes, en esa carpeta, en registros.
# Antes revisa el equipo: avisa de los programas que faltan y ofrece preparar lo del proyecto.
# Si un puerto está ocupado, avisa y usa el siguiente libre.
# Se abre con arrancar.cmd (doble clic).
# Solo trabaja con los dos proyectos que elige cada persona. Lo suyo (rutas, registros y respaldos) va en
# %LOCALAPPDATA%\Q-Human, fuera de los repositorios.
# Guardar en UTF-8 con BOM: PowerShell 5.1 lo necesita para las tildes.
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# Estilo: el «papel continuo» de Q-Human en modo oscuro (--qh-* de Q-Human_Frontend/src/styles/index.css).
$esc = [char]27
function Get-Color([string]$hex, [int]$plano = 38) {
    "$esc[$plano;2;$([Convert]::ToInt32($hex.Substring(0, 2), 16));$([Convert]::ToInt32($hex.Substring(2, 2), 16));$([Convert]::ToInt32($hex.Substring(4, 2), 16))m"
}
$papel = Get-Color '111a15' 48; $banda = Get-Color '16221b' 48; $riel = Get-Color '1f4d3a' 48
$tinta = Get-Color 'e6eee8'; $tenue = Get-Color 'a9b7ae'; $tenueRiel = Get-Color 'b9d4c5'
$verde = Get-Color '6fcf9c'; $rojo = Get-Color 'f28b82'; $calco = Get-Color '98aff0' # calco: solo lo que se puede pulsar
$negrita = "$esc[1m"; $normal = "$esc[22m"
$puertoApi = 8000; $puertoFront = 5173 # los del .env; si están ocupados se cambian más abajo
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
        "  $tinta${negrita}Q·Human$normal   ${tenueRiel}Entorno local   $color$estado"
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
    $Host.UI.RawUI.WindowTitle = "Q-Human - $titulo"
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
function Get-PuertoLibre([int]$puerto) { ($puerto + 1)..($puerto + 50) | Where-Object { Test-Libre $_ } | Select-Object -First 1 }

$Host.UI.RawUI.WindowTitle = 'Q-Human - arrancando'
Write-Host "$papel$esc[2J$esc[6;1H$esc[0m" -NoNewline
Show-Cabecera '○ Revisando el equipo'

$aqui = if ($PSScriptRoot) { $PSScriptRoot } else { $env:LANZADOR_RAIZ } # desde el .exe no hay archivo
$propia = Join-Path $env:LOCALAPPDATA 'Q-Human'
$null = New-Item -ItemType Directory -Force (Join-Path $propia 'registros'), (Join-Path $propia 'respaldos') -ErrorAction SilentlyContinue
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
    try { [IO.File]::Create((Join-Path $carpeta '.qhuman-prueba'), 1, 'DeleteOnClose').Close(); $true } catch { $false }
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
    if (-not $bien) { Write-Problema "No se pudo: $nombre" 'El motivo está en los mensajes de arriba.', 'Corrígelo y vuelve a abrir Q-Human.' }
    $bien
}

# --- Rutas de los proyectos ---
# Cada carpeta tiene que ser el proyecto de Q-Human, se llame como se llame.
$proyectos = [ordered]@{
    back  = @{ Carpeta = 'Q-human_back'; Url = 'https://github.com/DopoDev/Q-human_back.git'; Nombre = 'de la API (Q-human_back)'; Es = { param($r) (Test-Path -LiteralPath "$r\artisan") -and (Test-Path -LiteralPath "$r\app\Models\Trabajador.php") } }
    front = @{ Carpeta = 'Q-Human_Frontend'; Url = 'https://github.com/Jhoni-dev/Q-Human.git'; Nombre = 'del frontend (Q-Human_Frontend)'; Es = { param($r) (Test-Path -LiteralPath "$r\package.json") -and [bool](Select-String -LiteralPath "$r\package.json" -Pattern '"name":\s*"q-human"' -ErrorAction SilentlyContinue) } }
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
# Q-Human — espacio de trabajo (frontend + backend)

Esta carpeta no es un repositorio: agrupa dos repos git independientes. El contexto de cada uno
vive en su `AGENTS.md`; léelo antes de trabajar en él y no lo dupliques aquí:

- [`Q-Human_Frontend/AGENTS.md`](Q-Human_Frontend/AGENTS.md)
- [`Q-human_back/AGENTS.md`](Q-human_back/AGENTS.md)

| Carpeta            | Stack                                  | Comandos de verificación                 |
|--------------------|----------------------------------------|------------------------------------------|
| `Q-Human_Frontend` | React + Vite + TanStack Query, pnpm    | `pnpm lint`, `pnpm test`, `pnpm build`   |
| `Q-human_back`     | Laravel 12, Sanctum SPA, MariaDB, Pest | `./vendor/bin/pint`, `php artisan test`  |

## Reglas del espacio de trabajo

- Los docs dicen `../frontend/...` y `../backend/...`: aquí son `Q-Human_Frontend/` y `Q-human_back/`.
- Ejecuta cada comando dentro de su carpeta; git, commits y `CHANGELOG.md` van por repo.
- El contrato de la API lo define el frontend (`docs/*.md`, `src/mocks/index.ts`,
  `src/features/*/types.ts`). Un cambio de contrato toca los dos repos en la misma tarea.
- Para probar juntos, abre el `arrancar.cmd` del lanzador: API en `http://localhost:8000` y frontend en
  `http://localhost:5173`, con `VITE_API_MOCK=false`.
'@
$textoClaude = @'
@AGENTS.md

## Frontend

@Q-Human_Frontend/AGENTS.md

## Backend

@Q-human_back/AGENTS.md
'@

# Automática: descarga los dos repositorios en una carpeta «Q-Human». Si se interrumpe, al repetir sigue donde iba.
$descargados = Join-Path $propia 'descargados.txt' # lo que puede borrar desinstalar.ps1
function Install-Proyectos {
    if (-not (Test-Programa git)) {
        Write-Problema 'Falta Git' 'Hace falta para descargar los proyectos: git-scm.com/download/win', 'Instálalo y vuelve a abrir Q-Human.'
        return
    }
    while ($true) {
        Write-Linea "  ${tenue}Elige dónde crear la carpeta «Q-Human»…"
        $padre = Select-Carpeta 'Elige dónde crear la carpeta «Q-Human», con los dos proyectos dentro' $env:USERPROFILE $true
        if (-not $padre) { return }
        # Al reintentar es fácil elegir la propia carpeta Q-Human: no se crea otra dentro.
        $destino = if ((Split-Path $padre -Leaf) -eq 'Q-Human') { $padre } else { Join-Path $padre 'Q-Human' }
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
    Write-Linea "  ${negrita}¿Cómo quieres preparar Q-Human?$normal"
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
    $elegidas.anterior = $actuales.back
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
        if (-not $avisado) { Write-Problema 'Sin carpetas elegidas' 'Q-Human necesita saber dónde están los dos proyectos. Vuelve a abrirlo para elegirlas.' }
        return
    }
}
$back = $rutas.back; $front = $rutas.front
$automatica = [bool]$rutas.automatica # lo del proyecto se prepara sin preguntar

# Las respuestas guardadas eran para las otras carpetas. Solo al elegirlas $rutas es una hashtable.
if ($rutas -is [hashtable]) { Remove-Item -LiteralPath $opciones -ErrorAction SilentlyContinue }

# Se ofrece si no hay, o si el que hay abre algo que ya no existe (se movió la carpeta).
$acceso = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Q-Human.lnk'))
if (-not $acceso.TargetPath -or -not (Test-Path -LiteralPath $acceso.TargetPath)) {
    Write-Linea
    if (Read-Si '¿Creo un acceso directo en el escritorio?' $false) {
        try {
            $acceso.TargetPath = if ($PSScriptRoot) { Join-Path $aqui 'arrancar.cmd' } else { $env:LANZADOR_EXE }
            $acceso.WorkingDirectory = $aqui
            $icono = Join-Path $aqui 'Q-Human.ico'
            if (Test-Path -LiteralPath $icono) { $acceso.IconLocation = $icono }
            $acceso.Save()
            Write-Linea "  $verde● ${tenue}Acceso directo «Q-Human» creado en el escritorio"
        }
        catch { Write-Linea "  $rojo■ ${tinta}No se pudo crear el acceso directo: $($_.Exception.Message)" }
    }
}

# --- Revisión del equipo ---
# Una variable de Windows se impone al .env: la de otro proyecto (DB_DATABASE, APP_ENV…) apuntaría a su base.
# Se quitan solo para esta ventana.
Get-ChildItem -LiteralPath $back, $front -Filter '.env*' -File -Force | Select-String -Pattern '^\s*([A-Z][A-Z0-9_]*)=' |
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
$pedidas = ['curl', 'dom', 'fileinfo', 'gd', 'iconv', 'mbstring', 'openssl', 'pdo_mysql', 'simplexml', 'tokenizer', 'xmlreader', 'xmlwriter', 'zip', 'zlib'];
echo json_encode([
    'version' => PHP_VERSION,
    'sirve' => PHP_VERSION_ID >= 80200,
    'ini' => php_ini_loaded_file() ?: 'php.ini',
    'faltan' => implode(', ', array_filter($pedidas, fn ($e) => ! extension_loaded($e))),
    'vendor' => is_file('vendor/autoload.php') && ! array_diff_assoc($versiones(array_merge($lock['packages'], $lock['packages-dev'])), $versiones($instalado['packages'] ?? [])),
]);
'@ | php 2>$null | Select-Object -Last 1
    Pop-Location
    $php = try { $json | ConvertFrom-Json } catch { $null }
    if (-not $php) { $php = [pscustomobject]@{ version = "$(php -r 'echo PHP_VERSION;' 2>$null | Select-Object -Last 1)"; sirve = $false; faltan = ''; vendor = $true } }
    $version.PHP = $php.version
    if (-not $php.sirve -and $php.version -match '^(8\.[2-9]|8\.\d\d|9)') { Add-Falta 'PHP no pudo revisar el proyecto' "Tienes PHP $($php.version). Ejecuta «php -v» en una terminal para ver el error." }
    elseif (-not $php.sirve) { Add-Falta 'PHP es demasiado antiguo' "Tienes PHP $($php.version) y hace falta 8.2 o superior. Actualiza XAMPP." }
    if ($php.faltan) { Add-Falta "Faltan extensiones de PHP: $($php.faltan)" "Quita el «;» de su línea «extension=…» en $($php.ini)" }
    if (-not $php.vendor) {
        if (Test-Programa composer) { Add-Tarea 'Instalar las dependencias de la API (composer install)' $back { & (Get-Programa composer) install } }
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

$bdServidor = Read-Env DB_HOST '127.0.0.1'; $bdPuerto = Read-Env DB_PORT '3306'; $bdNombre = Read-Env DB_DATABASE 'qhuman'
$bd = "«$bdNombre» en $bdServidor`:$bdPuerto"
# Solo se crea o modifica desde aquí una base de este equipo: --force se salta la confirmación de Laravel.
$bdPropia = $bdServidor -in '127.0.0.1', 'localhost', '::1' -and (Read-Env APP_ENV 'local') -ne 'production'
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

# Una segunda copia comparte la base con la primera: necesita su misma APP_KEY para leer lo cifrado.
$envAnterior = if ($rutas.anterior) { Join-Path $rutas.anterior '.env' }
$claveNueva = $false
$faltaEnv = -not (Test-Path -LiteralPath (Join-Path $back '.env'))
$copiaEnv = $faltaEnv -and $envAnterior -and (Test-Path -LiteralPath $envAnterior)
if ($copiaEnv) {
    Add-Tarea 'Copiar la configuración de tu otra copia de la API (.env)' $back { Copy-Item -LiteralPath $envAnterior .env -ErrorAction Stop }
}
elseif ($faltaEnv) {
    Add-Tarea 'Crear la configuración de la API (.env, desde .env.example)' $back { Copy-Item .env.example .env -ErrorAction Stop }
}
if (-not $copiaEnv -and -not (Read-Env APP_KEY '')) {
    $claveNueva = $true
    Add-Tarea 'Crear la clave de cifrado (APP_KEY)' $back { php artisan key:generate }
}

if ($faltas) {
    foreach ($f in $faltas) { Write-Problema $f.Titulo $f.Detalle }
    Write-Linea "  ${tenue}Resuélvelo y vuelve a abrir Q-Human."
    Write-Linea
    $Host.UI.RawUI.WindowTitle = "Q-Human - faltan requisitos ($($faltas.Count))"
    Reset-Ventana
    return
}
# Otra ventana de Q-Human con este mismo proyecto: abrir otra duplica la cola.
$abierto = Get-CimInstance Win32_Process -Filter "Name='php.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match ' -S ' -and $_.CommandLine.IndexOf("$back\", [StringComparison]::OrdinalIgnoreCase) -ge 0 }
if ($abierto) {
    Write-Linea
    Write-Linea "  ${negrita}Q-Human ya está abierto en otra ventana$normal"
    Write-Linea "    ${tenue}Otra copia usaría la misma base de datos y otros puertos."
    Write-Linea
    if (-not (Read-Si '¿Abro otra copia?' $false)) {
        Write-Problema 'No se abrió otra copia' 'Sigue con la ventana que ya tienes, o ciérrala y vuelve a abrir Q-Human.'
        return
    }
}

# En Windows, artisan serve no falla con el puerto ocupado: hay que comprobarlo antes.
$avisos = @()
foreach ($servicio in 'API', 'front') {
    $puerto = if ($servicio -eq 'API') { $puertoApi } else { $puertoFront }
    if (Test-Libre $puerto) { continue }
    $libre = Get-PuertoLibre $puerto
    if (-not $libre) {
        Write-Problema "El puerto $puerto está ocupado" "Tampoco hay ninguno libre entre $($puerto + 1) y $($puerto + 50)."
        return
    }
    $dueno = Get-NetTCPConnection -State Listen -LocalPort $puerto -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).Name }
    $avisos += "Puerto $puerto ocupado$(if ($dueno) { " por $dueno" }): $servicio usa el $libre"
    if ($servicio -eq 'API') { $puertoApi = $libre } else { $puertoFront = $libre }
}
# Con otros puertos, el login (Sanctum) y los enlaces de los correos necesitan saberlos. Van por el entorno, sin tocar .env;
# artisan serve solo los respeta con --no-reload (los cambios de .env piden reiniciar).
$entornoApi = @{}; $sinRecarga = ''
if ($avisos) {
    $entornoApi = @{
        APP_URL = "http://localhost:$puertoApi"; FRONTEND_URL = "http://localhost:$puertoFront"
        SANCTUM_STATEFUL_DOMAINS = "localhost:$puertoFront,localhost:$puertoApi"
    }
    $sinRecarga = ' --no-reload'
}

if ($tareas) {
    Write-Linea
    Write-Linea "  ${negrita}Falta preparar el proyecto en este equipo$normal"
    foreach ($t in $tareas) { Write-Linea "    $tenue○ $tinta$($t.Nombre)" }
    Write-Linea
    if (-not $automatica -and -not (Read-Opcion 'preparar el proyecto' '¿Lo preparo ahora? Puede descargar paquetes de internet.' $true)) {
        Write-Problema 'Sin preparar' 'Q-Human no puede arrancar sin eso. Vuelve a abrir Q-Human cuando quieras.'
        return
    }
    foreach ($t in $tareas) { if (-not (Invoke-Tarea $t.Nombre $t.Carpeta $t.Hacer)) { return } }
}

# Esta marca existe mientras se crea la base: si sigue ahí, la creación se interrumpió.
$marca = Join-Path $propia 'base-a-medias.txt'
function New-Base([string]$orden) {
    Set-Content $marca $bd -Encoding UTF8 -ErrorAction Stop
    $bien = Invoke-Tarea 'Crear la base de datos con los datos de demostración' $back ([scriptblock]::Create("php artisan $orden --seed --force"))
    if ($bien) { Remove-Item $marca }
    $bien
}
if ($bdPropia -and (Test-Path $marca) -and (Get-Content $marca -Encoding UTF8) -eq $bd) {
    Write-Linea
    Write-Linea "  ${negrita}La base $bd quedó a medio crear$normal"
    Write-Linea "    ${tenue}Volver a crearla borra lo que tenga y carga los datos de demostración."
    Write-Linea
    if (Read-Si '¿La borro y la creo de nuevo?' $false) { if (-not (New-Base 'migrate:fresh')) { return } }
    else { Write-Linea "  ${tenue}Se sigue con ella: pueden faltar usuarios y datos." }
}

# Copia de la base antes de migrar; devuelve el nombre del archivo, o nada si no se pudo.
function New-Respaldo {
    $volcar = 'mysqldump', 'mariadb-dump', "$env:SystemDrive\xampp\mysql\bin\mysqldump.exe" | Where-Object { Get-Command $_ -CommandType Application -ErrorAction SilentlyContinue } | Select-Object -First 1
    if (-not $volcar) { return }
    $nombre = "respaldo-$bdNombre-$(Get-Date -Format 'yyyy-MM-dd-HHmmss').sql"
    $archivo = Join-Path $propia "respaldos\$nombre"
    $env:MYSQL_PWD = Read-Env DB_PASSWORD ''
    & $volcar "--host=$bdServidor" "--port=$bdPuerto" "--user=$(Read-Env DB_USERNAME 'root')" --single-transaction "--result-file=$archivo" $bdNombre 2>&1 | Out-Null
    $bien = $LASTEXITCODE -eq 0
    Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue
    if ($bien) { $archivo } else { Remove-Item $archivo -ErrorAction SilentlyContinue }
}

# La base: 0 al día, 2 con migraciones pendientes; con 1, el motivo está en la salida.
Push-Location -LiteralPath $back
$salida = (php artisan migrate:status --pending=2 2>&1 | Out-String)
$estado = $LASTEXITCODE
Pop-Location
$notas = @()
if ($claveNueva -and $estado -ne 1) {
    $notas += "La base $bd ya existía y esta copia tiene una clave nueva (APP_KEY)"
    $notas += 'No podrá leer los datos cifrados con la anterior: copia el .env de tu otra copia'
}
# Con tablas de otro programa, o sin las de Q-Human entre las aplicadas, la base no es nuestra: no se toca.
$ajena = if ($estado -eq 2) { $salida -match 'create_empresas_table' }
elseif ($salida -match 'Migration table not found') {
    Push-Location -LiteralPath $back
    "$(php artisan tinker --execute='echo count(Schema::getTables(Schema::getCurrentSchemaName()));' | Select-Object -Last 1)".Trim() -ne '0'
    Pop-Location
}
if ($ajena) {
    Write-Problema "La base $bd no parece de Q-Human" 'Tiene tablas de otro programa, así que no se modifica nada.', "Corrige DB_DATABASE en $back\.env."
    return
}
if ($estado -eq 2) {
    $cuantas = [regex]::Matches($salida, 'Pending').Count
    Write-Linea
    Write-Linea "  ${negrita}Migraciones pendientes en $bd`: $cuantas$normal"
    $aplicar = $false
    if (-not $bdPropia) { Write-Linea "    ${tenue}Es de producción o de otro servidor: aplícalas tú con «php artisan migrate»." }
    elseif ($respaldo = New-Respaldo) { $aplicar = $true; Write-Linea "    ${tenue}Respaldo guardado en $respaldo" }
    else {
        Write-Linea "    ${tenue}No se pudo hacer un respaldo automático y aplicarlas modifica tus datos."
        Write-Linea
        $aplicar = Read-Si '¿Las aplico sin respaldo?' $false
    }
    if ($aplicar) {
        if (-not (Invoke-Tarea 'Aplicar las migraciones' $back { php artisan migrate --force })) { return }
        $notas += "Migraciones aplicadas: $cuantas$(if ($respaldo) { ". Respaldo: $respaldo" })"
    }
    else { $notas += "Migraciones sin aplicar: $cuantas. Algunas pantallas pueden fallar" }
}
elseif ($estado -ne 0) {
    if ($salida -match '\[1045\]') {
        Write-Problema 'MariaDB rechaza el usuario o la contraseña' "Corrige DB_USERNAME y DB_PASSWORD en $back\.env."
        return
    }
    if ($salida -notmatch '\[1049\]|Migration table not found') {
        Write-Host $salida
        Write-Problema 'No se pudo revisar la base de datos' 'El motivo está en los mensajes de arriba.'
        return
    }
    if (-not $bdPropia) {
        Write-Problema "La base $bd no existe o está vacía" "Es de producción o de otro servidor: créala tú o corrige DB_HOST y APP_ENV en $back\.env."
        return
    }
    Write-Linea
    Write-Linea "  ${negrita}La base $bd no existe o está vacía$normal"
    Write-Linea "    ${tenue}Se crea con los datos de demostración (usuarios en el README de la API)."
    Write-Linea
    if (-not $automatica -and -not (Read-Si '¿La creo ahora?' $true)) {
        Write-Problema 'Sin base de datos' 'Q-Human no puede arrancar sin ella.'
        return
    }
    if (-not (New-Base 'migrate')) { return }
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

# La salida de los tres se lee aquí para ponerle la etiqueta de su servicio.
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
                Nombre = $nombre; Etiqueta = "$(Get-Color $color)$negrita$("[$nombre]".PadRight(8))$normal$tinta"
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
                if ($listos.Count -eq 3) { Show-EnMarcha }
            }
        }
    }
}

# Cuando los tres han dicho que están listos, no antes.
function Show-EnMarcha {
    $Host.UI.RawUI.WindowTitle = 'Q-Human - en marcha'
    Show-Cabecera '● En marcha' $verde $true
}

$caidos = @()
try {
    Start-Fija
    Show-Cabecera '○ Arrancando'
    Write-Linea "  $verde● ${tenue}Equipo listo: PHP $($version.PHP), Node $($version.Node) y MariaDB"
    foreach ($aviso in $notas + $avisos) { Write-Linea "  $(Get-Color 'f0b45a')○ $tinta$aviso" }
    if ($registro) { Write-Linea "  ${tenue}El historial completo de mensajes queda en %LOCALAPPDATA%\Q-Human\registros" }
    Write-Linea

    # --ansi y FORCE_COLOR: sin ellos no hay colores, porque la salida ya no va directa a la ventana.
    # COLUMNS: Laravel rellena con puntos hasta ese ancho; se descuentan el margen y la etiqueta.
    $entornoApi.COLUMNS = "$([Math]::Max(40, $ancho - 12))"
    # Colores de categoría de las gráficas de la aplicación, en tono claro: ninguno es un color de estado.
    Start-Servicio 'API' '7fb2f0' 'Server running' $back php "artisan serve --port=$puertoApi --ansi$sinRecarga" $entornoApi
    Start-Servicio 'cola' 'b3abf2' 'Processing jobs' $back php 'artisan queue:listen --tries=1 --timeout=0 --ansi' $entornoApi
    # Vite directo y no con pnpm: su .cmd pregunta si terminar el lote al pulsar Ctrl+C.
    Start-Servicio 'front' '5cc4a0' 'ready in' $front node "node_modules/vite/bin/vite.js --port $puertoFront --strictPort --clearScreen false" @{
        VITE_API_MOCK = 'false'; VITE_API_PROXY_TARGET = "http://localhost:$puertoApi"; FORCE_COLOR = '1'
    }

    while (-not ($caidos = @($servicios.Keys | Where-Object { $servicios[$_].HasExited }))) {
        if ([Console]::WindowWidth -ne $ancho -or [Console]::WindowHeight -ne $alto) {
            Start-Fija
            if ($listos.Count -eq 3) { Show-EnMarcha } else { Show-Cabecera '○ Arrancando' }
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
        $Host.UI.RawUI.WindowTitle = 'Q-Human - detenido'
        Write-Linea
        Write-Linea "  $tenue○ Detenido. Abre Q-Human para volver a empezar."
        Write-Linea
        Reset-Ventana
    }
}
