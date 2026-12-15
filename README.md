# Lanzadores

Programas que preparan y arrancan proyectos en un equipo de desarrollo. Cada proyecto tiene su carpeta
y su propio lanzador; no comparten código.

| Carpeta | Proyecto | Qué arranca | Instalador |
| --- | --- | --- | --- |
| [`q-human`](q-human/README.md) | Q-Human | API (Laravel), cola y frontend (Vite) | [Descargar `Q-Human.exe`](https://github.com/Jhoni-dev/lanzadores/releases?q=q-human) |

Los instaladores están en [Releases](https://github.com/Jhoni-dev/lanzadores/releases), no entre los archivos del repositorio. Cada versión lleva el nombre
de su proyecto en la etiqueta (`q-human-v1.0.0`). Se generan con el `crear-exe.cmd` de cada carpeta.

## Añadir un proyecto

Crea su carpeta con su `README.md` y súmalo a la tabla. Si se parece a Q-Human (Laravel + Vite), copia
`q-human` y cambia en `arrancar.ps1` los repositorios y cómo se reconocen (`$proyectos`), los programas y
versiones que pide, los servicios (`Start-Servicio`), la guía para agentes (`$textoAgents`), el nombre de la
carpeta de datos (`$propia`) y, si la base es otra, la migración que la identifica (`$ajena`).
