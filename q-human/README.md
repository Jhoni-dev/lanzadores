# Lanzador de Q-Human

`Q-Human.exe` abre en una ventana la API, la cola y el frontend. Ctrl+C o cerrarla detiene los tres.

## Descargar e instalar

1. Descarga `Q-Human.exe` de la versión más reciente en [Releases](https://github.com/Jhoni-dev/lanzadores/releases?q=q-human). Puedes guardarlo
   donde quieras.
2. Ábrelo. No está firmado: si Windows muestra un aviso, comprueba que lo descargaste de este repositorio.
3. Elige **A** (automática) o **M** (manual). La automática puede tardar varios minutos la primera vez.

Necesitas acceso en GitHub a `Jhoni-dev/Q-Human` y `DopoDev/Q-human_back`, que son privados. No se actualiza
solo: para cambiar de versión, descarga la nueva y reemplaza el archivo.

## Cómo funciona

- **Primera vez:** *Automática* descarga los dos repositorios y lo prepara todo; *Manual* usa las carpetas que ya tienes. Después se cambia con **C** al abrir.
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

## Publicar una versión

1. Prueba el cambio con `arrancar.cmd`, sube el número en `Q-Human.cs` (`AssemblyVersion`) y haz commit y push.
2. Ejecuta `crear-exe.cmd`.
3. Crea una *Release* con la etiqueta `q-human-vX.Y.Z` y adjunta `Q-Human.exe`.
