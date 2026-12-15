# Comprueba con datos falsos qué borra cada desinstalar.cmd. Uso: powershell -ExecutionPolicy Bypass -File probar-desinstalar.ps1
$temporal = Join-Path $env:TEMP "probar-desinstalar (1) $PID"
$anterior = $env:LOCALAPPDATA
$env:LOCALAPPDATA = $temporal
$script:fallos = 0

function Test-Caso([string]$carpeta, [string]$nombre, [string]$caso, [string]$respuestas, [string[]]$quedan, [bool]$abierto = $false) {
    $datos = Join-Path $temporal $nombre
    if (Test-Path -LiteralPath $temporal) { Remove-Item -LiteralPath $temporal -Recurse -Force }
    $null = New-Item -ItemType Directory -Force "$datos\registros", "$temporal\Otro"
    $archivos = 'registros\en-uso', 'rutas.json', 'opciones.txt'
    if ($nombre -eq 'Q-Human') { $null = New-Item -ItemType Directory "$datos\respaldos"; $archivos += 'respaldos\uno.sql', 'base-a-medias.txt' }
    foreach ($a in $archivos) { [IO.File]::WriteAllText("$datos\$a", '{}') }
    [IO.File]::WriteAllText("$temporal\Otro\ajeno.txt", 'x')
    # Copia sin la línea del acceso directo, que actuaría en el escritorio de verdad.
    [IO.File]::WriteAllLines("$temporal\prueba.cmd", @(Get-Content "$PSScriptRoot\$carpeta\desinstalar.cmd" | Where-Object { $_ -notmatch '\.lnk' }))
    [IO.File]::WriteAllText("$temporal\teclas.txt", $respuestas)

    $uso = if ($abierto) { [IO.File]::Open("$datos\registros\en-uso", 'Open', 'ReadWrite', 'ReadWrite') }
    $null = cmd /c "`"$temporal\prueba.cmd`" < `"$temporal\teclas.txt`" 2>&1"
    if ($uso) { $uso.Close() }

    if ($quedan -contains '*') { $quedan = $archivos }
    $hay = @(if (Test-Path -LiteralPath $datos) { Get-ChildItem -LiteralPath $datos -Recurse -File | ForEach-Object { $_.FullName.Substring($datos.Length + 1) } })
    $bien = ((@($hay) | Sort-Object) -join '|') -eq ((@($quedan) | Sort-Object) -join '|') -and (Test-Path -LiteralPath "$temporal\Otro\ajeno.txt")
    if (-not $bien) { $script:fallos++ }
    "$(if ($bien) { 'bien ' } else { 'FALLA' }) $nombre`: $caso$(if (-not $bien) { " (queda: $($hay -join ', '))" })"
}

try {
    Test-Caso 'omnia' 'OMNIA' 'cancelar no borra nada' "n`r`n`r`n" '*'
    Test-Caso 'omnia' 'OMNIA' 'aceptar borra todo' "s`r`n`r`n" @()
    Test-Caso 'omnia' 'OMNIA' 'abierto no borra nada' "s`r`n`r`n" '*' $true
    Test-Caso 'q-human' 'Q-Human' 'cancelar no borra nada' "`r`n`r`n" '*'
    Test-Caso 'q-human' 'Q-Human' 'conserva los respaldos' "s`r`n`r`n`r`n" 'respaldos\uno.sql', 'base-a-medias.txt'
    Test-Caso 'q-human' 'Q-Human' 'borra los respaldos si se acepta' "s`r`ns`r`n`r`n" 'base-a-medias.txt'
    Test-Caso 'q-human' 'Q-Human' 'abierto no borra nada' "s`r`ns`r`n`r`n" '*' $true
}
finally {
    $env:LOCALAPPDATA = $anterior
    Remove-Item -LiteralPath $temporal -Recurse -Force -ErrorAction SilentlyContinue
}
exit $script:fallos
