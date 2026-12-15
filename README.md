# Lanzadores

Programas que preparan y arrancan proyectos en un equipo de desarrollo. Cada proyecto tiene su carpeta
y su propio lanzador; solo comparten lo que genera el `.exe`.

| Carpeta | Proyecto | Qué arranca | Instalador |
| --- | --- | --- | --- |
| [`q-human`](q-human/README.md) | Q-Human | API (Laravel), cola y frontend (Vite) | [Descargar `Q-Human.zip`](https://github.com/Jhoni-dev/lanzadores/releases?q=q-human) |
| [`omnia`](omnia/README.md) | OMNIA | API (Laravel), cola, frontend (Vite) y, si se piden, tareas programadas | [Descargar `OMNIA.zip`](https://github.com/Jhoni-dev/lanzadores/releases?q=omnia) |

Los instaladores están en [Releases](https://github.com/Jhoni-dev/lanzadores/releases), no entre los archivos del repositorio. Cada versión lleva el nombre
de su proyecto en la etiqueta (`q-human-v1.0.0`). Se reparten como
`.zip` con los scripts a la vista, no como `.exe`: sin firma, Defender los toma por virus.

## Crear un .exe

Abre `crear-exe.cmd` y escribe qué lanzador quieres convertir, o ejecuta `crear-exe.cmd omnia`. El `.exe` queda en la
carpeta del lanzador, con su `arrancar.ps1` dentro (`Lanzador.cs` es el programa que lo ejecuta), y toma el nombre y el
icono del `.ico` que haya en ella. Si ya hay uno, muestra su fecha y pregunta si lo reemplaza; al terminar, ofrece crear un acceso directo.
Repítelo cada vez que cambie `arrancar.ps1`.

**No lo repartas sin firmar:** Defender retiró el de Q-Human 1.0.0 como virus.

## Añadir un proyecto

Crea su carpeta con su `README.md` y su `.ico`, y súmalo a la tabla. Si se parece a Q-Human (Laravel + Vite), copia
`q-human` y cambia en `arrancar.ps1` los repositorios y cómo se reconocen (`$proyectos`), los programas y
versiones que pide, los servicios (`Start-Servicio`), la guía para agentes (`$textoAgents`), el nombre de la
carpeta de datos (`$propia`) y, si la base es otra, la migración que la identifica (`$ajena`).
