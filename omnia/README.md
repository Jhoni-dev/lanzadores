# Lanzador de OMNIA

`arrancar.cmd` abre en una ventana la API, la cola, el frontend y, si las pides, las tareas programadas. Ctrl+C o
cerrarla detiene todo.

## Descargar e instalar

1. Descarga `OMNIA.zip` de la versión más reciente en [Releases](https://github.com/Jhoni-dev/lanzadores/releases?q=omnia).
2. Extráelo completo (clic derecho → *Extraer todo*) en la carpeta que quieras y abre `arrancar.cmd`. Windows puede
   avisar de que viene de internet: comprueba que lo descargaste de este repositorio.
3. Elige **A** (automática) o **M** (manual). La automática puede tardar más de diez minutos la primera vez.
4. Si avisa de que falta la base, pide un respaldo (`.sql`) al equipo, impórtalo en una base nueva y escribe su nombre en
   `DB_DATABASE`, en el `.env` de `royal_back`. Vuelve a abrir `arrancar.cmd`.
5. Responde si quieres arrancar también las tareas programadas. Intro es «No», lo normal para desarrollar. Un
   «sí» se guarda para esas bases.
6. Responde si quieres abrir el código en Visual Studio Code. Intro es «No».

Cuando la cabecera diga «En marcha», abre http://localhost:5173 o la dirección que muestre.

Necesitas acceso en GitHub a `johaoRamirezRoyal/royal_back` y `Jhoni-dev/frontend-New_S.A.M.I`. No se actualiza
solo: para cambiar de versión, descarga la nueva y reemplaza la carpeta.

## Desinstalar

Cierra OMNIA y abre `desinstalar.cmd`. Tras confirmar, borra:

- lo que guardó en `%LOCALAPPDATA%\OMNIA` y los accesos directos del escritorio que lo abren;
- el lanzador, incluido el `.exe`. Si la carpeta es una copia de git, solo el `.exe`.

Pregunta aparte (Intro es «No») por:

- los proyectos que descargó la opción **Automática**, con su `.env` y los archivos subidos. Si tienen cambios, commits sin
  subir o un `git stash`, los conserva. Solo conoce los descargados desde la versión 1.3.0.

**Nunca borra la base de datos ni los proyectos que elegiste con Manual.**

## Cómo funciona

- **Primera vez:** *Automática* descarga los dos repositorios y prepara dependencias y `.env`; *Manual* usa las carpetas
  que ya tienes. Después se cambia con **C** al abrir.
- **Necesita:** Windows 10 u 11, PHP 8.2+, Node 20.19 o 22.12+, MariaDB (XAMPP sirve), Composer, pnpm y Git.
  Si falta algo, lo dice.
- **Dependencias:** en cada arranque comprueba si están al día y, si no, propone instalarlas. Si `composer.json` cambió,
  usa `composer update`, que también puede subir otros paquetes, porque `royal_back` no versiona `composer.lock`.
- **Bases de datos:** el lanzador solo las lee. No las crea, porque OMNIA tiene tablas sin migración, ni aplica migraciones: avisa de
  cuántas faltan en la de cada colegio. Solo es imprescindible la principal (`DB_DATABASE`).
- **Cola y tareas programadas:** solo arrancan con `APP_ENV=local` y todas las bases en este equipo; en una compartida harían
  el trabajo de producción. Las tareas, además, se preguntan (por defecto, no), y un «sí» las deja activadas
  para esas bases: con un respaldo de producción
  corrigen el reloj de las terminales de asistencia reales y, si `MAIL_MAILER` no es `log`, envían correos de verdad.
- **Editor:** si Visual Studio Code está instalado, pregunta en cada arranque si lo abre. Abre la carpeta que reúne los dos
  proyectos o, si están en sitios distintos, los dos en una ventana.
- **Acceso directo:** pregunta si lo crea en el escritorio mientras no haya uno, o si el que hay dejó de funcionar.
- **Respuestas guardadas:** un «sí» a preparar el proyecto o a arrancar las tareas programadas se guarda; un «no» se vuelve
  a preguntar. El de las tareas vale solo para las bases de ese momento: con otras, pregunta de nuevo. El editor y
  `composer update` se preguntan siempre. Para olvidarlas, pulsa **O** al abrir o elige otras carpetas.
- **Puertos:** 8000 y 5173; si están ocupados, avisa y usa otros. El frontend solo puede usar 5174, 3000 o 4000, los que
  acepta la API (`config/cors.php`), y entrar con Google solo funciona con la API en el 8000.
- **Sus datos** (rutas y registros) están en `%LOCALAPPDATA%\OMNIA`.
- El `.env` que crea trae sin rellenar las claves de Google, Cloudinary y países: pídelas al equipo si las necesitas.
  También trae una `APP_KEY` nueva, que no lee lo cifrado con otra (por ejemplo, las contraseñas de las terminales).
  Si instalas otra copia con **C**, copia los `.env` de la que ya tenías.

## Archivos

| Archivo | Para qué |
| --- | --- |
| `arrancar.cmd` | Lo que se abre. Busca PowerShell y ejecuta `arrancar.ps1`. |
| `desinstalar.cmd`, `desinstalar.ps1` | El desinstalador. |
| `arrancar.ps1` | El lanzador. UTF-8 **con BOM**: PowerShell 5.1 lo necesita para las tildes. |
| `probar.ps1` | Comprueba cuándo pueden arrancar la cola y las tareas. No va en el `.zip`. |
| `OMNIA.ico` | Icono del acceso directo, e icono y nombre del `.exe` que genera el [`crear-exe.cmd`](../README.md#crear-un-exe) de la raíz. |

## Publicar una versión

1. Ejecuta `probar-desinstalar.ps1` y `omnia\probar.ps1` (con `powershell -ExecutionPolicy Bypass -File`), prueba el cambio con `arrancar.cmd` y haz commit y push.
2. En la raíz del repositorio: `git archive -o OMNIA.zip HEAD omnia/arrancar.cmd omnia/arrancar.ps1 omnia/desinstalar.cmd omnia/desinstalar.ps1 omnia/OMNIA.ico`
3. Crea una *Release* con la etiqueta `omnia-vX.Y.Z` y adjunta `OMNIA.zip`.
