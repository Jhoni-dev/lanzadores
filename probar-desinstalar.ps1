# Comprueba con datos falsos qué borra cada desinstalador. Uso: powershell -ExecutionPolicy Bypass -File probar-desinstalar.ps1
# Todo ocurre en una carpeta temporal, también el escritorio. Necesita Git.
$t = Join-Path $env:TEMP "probar-desinstalar (1) $PID"
$antes = $env:LOCALAPPDATA
$script:fallos = 0

function Set-Archivo([string]$ruta, [string]$texto = 'x') { $null = New-Item -ItemType Directory -Force (Split-Path $ruta); [IO.File]::WriteAllText($ruta, $texto) }
function New-Acceso([string]$ruta, [string]$abre) { $null = New-Item -ItemType Directory -Force (Split-Path $ruta); $a = (New-Object -ComObject WScript.Shell).CreateShortcut($ruta); $a.TargetPath = $abre; $a.Save() }
function Invoke-Git { git -c user.name=prueba -c user.email=prueba@example.com @args 2>&1 | Out-Null; if ($LASTEXITCODE) { throw "git $args" } }

# Monta un equipo falso, responde y compara. «existe» y «falta»: rutas dentro de la carpeta temporal.
function Test-Caso([string]$carpeta, [string]$nombre, [string]$caso, [string[]]$respuestas, [string[]]$existe, [string[]]$falta, [scriptblock]$antesDe = {}) {
    if (Test-Path -LiteralPath $t) { cmd /c "rd /s /q `"$t`"" }
    $l = "$t\lanzador"; $d = "$t\datos\$nombre"; $p = "$t\proyectos"
    foreach ($a in 'arrancar.cmd', 'arrancar.ps1', 'desinstalar.cmd', 'desinstalar.ps1', "$nombre.ico") { Set-Archivo "$l\$a"; Copy-Item "$PSScriptRoot\$carpeta\$a" "$l\$a" }
    Set-Archivo "$l\$nombre.exe"
    $guion = [IO.File]::ReadAllText("$l\desinstalar.ps1")
    $escritorio = "[Environment]::GetFolderPath('Desktop')"
    if (-not $guion.Contains($escritorio)) { throw 'La prueba ya no puede sustituir el escritorio.' }
    [IO.File]::WriteAllText("$l\desinstalar.ps1", $guion.Replace($escritorio, "'$t\escritorio'"), (New-Object Text.UTF8Encoding $true))
    New-Acceso "$t\escritorio\a mano.lnk" "$l\$nombre.exe"
    New-Acceso "$t\escritorio\ajeno.lnk" "$env:SystemRoot\notepad.exe"
    foreach ($a in 'registros\en-uso', 'rutas.json', 'opciones.txt') { Set-Archivo "$d\$a" }

    Invoke-Git init -q --bare "$t\remoto.git"
    foreach ($r in 'api', 'front') {
        Invoke-Git clone -q "$t\remoto.git" "$p\$r"
        Set-Archivo "$p\$r\.gitignore" ".env`nvendor/"; Invoke-Git -C "$p\$r" add .
        Invoke-Git -C "$p\$r" commit -q -m $r; Invoke-Git -C "$p\$r" push -q origin "HEAD:$r"; Invoke-Git -C "$p\$r" fetch -q
        Set-Archivo "$p\$r\.env"
    }
    Set-Archivo "$t\fuera\importante.txt"
    $null = New-Item -ItemType Directory "$p\api\vendor"; $null = New-Item -ItemType Junction -Path "$p\api\vendor\enlace" -Value "$t\fuera"
    Set-Archivo "$p\AGENTS.md"
    [IO.File]::WriteAllLines("$d\descargados.txt", [string[]]("$p\api", "$p\front", "$p\AGENTS.md|$((Get-Item "$p\AGENTS.md").LastWriteTimeUtc.Ticks)"))
    $uso = & $antesDe

    $env:LOCALAPPDATA = "$t\datos"
    Set-Archivo "$t\teclas.txt" (($respuestas -join "`r`n") + "`r`n`r`n")
    $salida = cmd /c "`"$l\desinstalar.cmd`" < `"$t\teclas.txt`" 2>&1"
    $env:LOCALAPPDATA = $antes
    if ($uso -is [IDisposable]) { $uso.Dispose() }

    $mal = @($existe + 'fuera\importante.txt', 'escritorio\ajeno.lnk' | ForEach-Object { $_ } | Where-Object { -not (Test-Path -LiteralPath "$t\$_") } | ForEach-Object { "falta $_" }) +
        @($falta | Where-Object { $_ -and (Test-Path -LiteralPath "$t\$_") } | ForEach-Object { "sigue $_" })
    if ($mal) { $script:fallos++ }
    "$(if ($mal) { 'FALLA' } else { 'bien ' }) $nombre`: $caso"
    if ($mal) { "      $($mal -join '; ')"; $salida | ForEach-Object { "      | $_" } }
}

try {
    foreach ($x in @('omnia', 'OMNIA'), @('q-human', 'Q-Human')) {
        $c, $n = $x
        $todo = "lanzador\$n.exe", 'lanzador\arrancar.ps1', 'lanzador\desinstalar.cmd', "datos\$n\rutas.json", "datos\$n\registros\en-uso", 'escritorio\a mano.lnk', 'proyectos\api\.env', 'proyectos\front'
        $propio = 'lanzador', "datos\$n", 'escritorio\a mano.lnk'
        Test-Caso $c $n 'cancelar no borra nada' '' $todo
        Test-Caso $c $n 'abierto no borra nada' 's', 's' $todo @() { [IO.File]::Open("$d\registros\en-uso", 'Open', 'ReadWrite', 'ReadWrite') }
        Test-Caso $c $n 'con el .exe en uso no borra nada' 's', 's' $todo @() { [IO.File]::Open("$l\$nombre.exe", 'Open', 'Read', 'Read') }
        Test-Caso $c $n 'aceptar borra el lanzador y conserva los proyectos' 's', '' 'proyectos\api\.env', 'proyectos\front', 'proyectos\AGENTS.md' $propio
        Test-Caso $c $n 'borra los proyectos descargados si se acepta' 's', 's' @() ($propio + 'proyectos')
        Test-Caso $c $n 'conserva cambios sin confirmar y commits sin subir' 's', 's' 'proyectos\api\nuevo.txt', 'proyectos\front\.env', 'proyectos\AGENTS.md' $propio {
            Set-Archivo "$p\api\nuevo.txt"; Invoke-Git -C "$p\front" commit -q --allow-empty -m local }
        Test-Caso $c $n 'conserva un stash y borra el otro proyecto' 's', 's' 'proyectos\api\.env', 'proyectos\AGENTS.md' ($propio + 'proyectos\front') {
            Set-Archivo "$p\api\.gitignore" ".env`nvendor/`notro"; Invoke-Git -C "$p\api" stash }
        Test-Caso $c $n 'conserva la guía editada y los archivos ajenos' 's', 's' 'proyectos\AGENTS.md', 'lanzador\mio.txt' ("datos\$n", 'proyectos\api', 'lanzador\arrancar.ps1', 'lanzador\desinstalar.cmd') {
            (Get-Item "$p\AGENTS.md").LastWriteTime = (Get-Date).AddHours(1); Set-Archivo "$l\mio.txt" }
        Test-Caso $c $n 'sin registro de descargas no ofrece los proyectos' 's', 's' 'proyectos\api\.env', 'proyectos\front' $propio { Remove-Item "$d\descargados.txt" }
        Test-Caso $c $n 'en una copia de git solo borra el .exe' 's', '' 'lanzador\arrancar.ps1', 'lanzador\desinstalar.cmd', 'lanzador\desinstalar.ps1' ("lanzador\$n.exe", "datos\$n", 'escritorio\a mano.lnk') {
            $null = New-Item -ItemType Directory "$t\.git" }
    }
    $conRespaldo = { Set-Archivo "$d\respaldos\uno.sql"; Set-Archivo "$d\base-a-medias.txt" }
    Test-Caso 'q-human' 'Q-Human' 'conserva los respaldos' 's', 's', '' 'datos\Q-Human\respaldos\uno.sql', 'datos\Q-Human\base-a-medias.txt' 'lanzador', 'proyectos', 'datos\Q-Human\rutas.json' $conRespaldo
    Test-Caso 'q-human' 'Q-Human' 'borra los respaldos si se acepta' 's', '', 's' 'proyectos\api', 'datos\Q-Human\base-a-medias.txt' 'lanzador', 'datos\Q-Human\respaldos' $conRespaldo
}
finally {
    $env:LOCALAPPDATA = $antes
    if (Test-Path -LiteralPath $t) { cmd /c "rd /s /q `"$t`"" }
}
exit $script:fallos
