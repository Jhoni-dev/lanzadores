# Lanzador de Q-Human

`arrancar.cmd` abre en una ventana la API, la cola y el frontend. Ctrl+C o cerrarla detiene los tres.

## Descargar e instalar

1. Descarga `Q-Human.zip` de la versión más reciente en [Releases](https://github.com/Jhoni-dev/lanzadores/releases?q=q-human).
2. Extráelo completo (clic derecho → *Extraer todo*) en la carpeta que quieras y abre `arrancar.cmd`. Windows puede
   avisar de que viene de internet: comprueba que lo descargaste de este repositorio.
3. Elige **A** (automática) o **M** (manual). La automática puede tardar varios minutos la primera vez.

Necesitas acceso en GitHub a `Jhoni-dev/Q-Human` y `DopoDev/Q-human_back`, que son privados. No se actualiza
solo: para cambiar de versión, descarga la nueva y reemplaza la carpeta.

## Desinstalar

Cierra Q-Human y abre `desinstalar.cmd`. Tras confirmar, borra:

- lo que guardó en `%LOCALAPPDATA%\Q-Human` y los accesos directos del escritorio que lo abren;
- el lanzador, incluido el `.exe`. Si la carpeta es una copia de git, solo el `.exe`.

Pregunta aparte (Intro es «No») por:

- los proyectos que descargó la opción **Automática**, con su `.env` y los archivos subidos. Si tienen cambios, commits sin
  subir o un `git stash`, los conserva. Solo conoce los descargados desde la versión 1.3.0.
- los respaldos de la base de datos.

**Nunca borra la base de datos ni los proyectos que elegiste con Manual.**

## Cómo funciona

- **Primera vez:** *Automática* descarga los dos repositorios y lo prepara todo; *Manual* usa las carpetas que ya tienes. Después se cambia con **C** al abrir.
- **Necesita:** Windows 10 u 11, PHP 8.2+, Node 20.19 o 22.12+, MariaDB (XAMPP sirve), Composer, pnpm y Git.
  Si falta algo, lo dice.
- **Base de datos:** la crea si no existe y aplica las migraciones pendientes, con un respaldo previo. No toca
  bases de producción, de otro servidor ni con tablas de otro programa.
- **Editor:** si Visual Studio Code está instalado, pregunta en cada arranque si lo abre (Intro es «No»). Abre la carpeta que
  reúne los dos proyectos o, si están en sitios distintos, los dos en una ventana.
- **Acceso directo:** pregunta si lo crea en el escritorio mientras no haya uno, o si el que hay dejó de funcionar.
- **Respuestas guardadas:** un «sí» a preparar el proyecto se guarda; un «no» se vuelve a preguntar. El editor y lo que
  puede perder datos se preguntan siempre. Para olvidarlas, pulsa **O** al abrir o elige otras carpetas.
- **Puertos:** 8000 y 5173; si están ocupados, avisa y usa los siguientes libres.
- **Sus datos** (rutas, registros y respaldos) están en `%LOCALAPPDATA%\Q-Human`. Los respaldos contienen datos
  personales y no se borran solos.

## Archivos

| Archivo | Para qué |
| --- | --- |
| `arrancar.cmd` | Lo que se abre. Busca PowerShell y ejecuta `arrancar.ps1`. |
| `desinstalar.cmd`, `desinstalar.ps1` | El desinstalador. |
| `arrancar.ps1` | El lanzador. UTF-8 **con BOM**: PowerShell 5.1 lo necesita para las tildes. |
| `Q-Human.ico` | Icono del acceso directo, e icono y nombre del `.exe` que genera el [`crear-exe.cmd`](../README.md#crear-un-exe) de la raíz. **No lo repartas sin firmar:** Defender retiró el de la 1.0.0 como `Trojan:Win32/Wacatac.B!ml`. |

Si a alguien le sale una alerta de Defender, que **no pulse «Permitir»**: autoriza todo lo que reciba ese nombre, también
virus reales. Que avise para revisarlo.

## Publicar una versión

1. Ejecuta `powershell -ExecutionPolicy Bypass -File probar-desinstalar.ps1`, prueba el cambio con `arrancar.cmd` y haz commit y push.
2. En la raíz del repositorio: `git archive -o Q-Human.zip HEAD q-human/arrancar.cmd q-human/arrancar.ps1 q-human/desinstalar.cmd q-human/desinstalar.ps1 q-human/Q-Human.ico`
3. Crea una *Release* con la etiqueta `q-human-vX.Y.Z` y adjunta `Q-Human.zip`.
