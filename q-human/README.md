# Lanzador de Q-Human

`Q-Human.exe` abre en una ventana la API, la cola y el frontend. Ctrl+C o cerrarla detiene los tres.

- **Primera vez:** *Automática* descarga los dos repositorios (privados: hace falta acceso en GitHub) y lo
  prepara todo; *Manual* usa las carpetas que ya tienes. Después se cambia con **C** al abrir.
- **Necesita:** Windows 10 u 11, PHP 8.2+, Node 20.19 o 22.12+, MariaDB (XAMPP sirve), Composer, pnpm y Git.
  Si falta algo, lo dice.
- **Base de datos:** la crea si no existe y aplica las migraciones pendientes, con un respaldo previo. No toca
  bases de producción, de otro servidor ni con tablas de otro programa.
- **Puertos:** 8000 y 5173; si están ocupados, avisa y usa los siguientes libres.
- **Sus datos** (rutas, registros y respaldos) están en `%LOCALAPPDATA%\Q-Human`. Los respaldos contienen datos
  personales y no se borran solos.

## Archivos

| Archivo | Para qué |
| --- | --- |
| `arrancar.ps1` | El lanzador. UTF-8 **con BOM**: PowerShell 5.1 lo necesita para las tildes. |
| `Q-Human.cs`, `Q-Human.ico` | El `.exe`, que lleva `arrancar.ps1` dentro. |
| `crear-exe.cmd` | Genera `Q-Human.exe`. Ejecútalo tras cada cambio. No requiere instalar nada. |
| `arrancar.cmd` | Abre `arrancar.ps1` sin generar el `.exe`, para probar cambios. |
