# Comprueba cuándo pueden arrancar la cola y las tareas (Test-BdPropia, de arrancar.ps1). Uso: powershell -File omnia\probar.ps1
$arbol = [Management.Automation.Language.Parser]::ParseFile("$PSScriptRoot\arrancar.ps1", [ref]$null, [ref]$null)
. ([scriptblock]::Create($arbol.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-BdPropia' }, $true).Extent.Text))

$casos = @(
    @{ Nombre = 'todo local'; Entorno = 'local'; Servidores = '127.0.0.1', 'localhost', '::1'; Espera = $true }
    @{ Nombre = 'un colegio en otro servidor'; Entorno = 'local'; Servidores = '127.0.0.1', '10.0.0.5', '127.0.0.1'; Espera = $false }
    @{ Nombre = 'APP_ENV=production'; Entorno = 'production'; Servidores = @('127.0.0.1'); Espera = $false }
)
$fallos = 0
foreach ($c in $casos) {
    $bien = (Test-BdPropia @{ entorno = $c.Entorno; bases = @($c.Servidores | ForEach-Object { @{ servidor = $_ } }) }) -eq $c.Espera
    if (-not $bien) { $fallos++ }
    "$(if ($bien) { 'bien ' } else { 'FALLA' }) $($c.Nombre)"
}
exit $fallos
