# Lanzadores

Cada carpeta es el lanzador de un proyecto; solo comparten `crear-exe.cmd` y `Lanzador.cs`, que generan el `.exe`. Cómo funciona y cómo se publica está en
su `README.md`; cómo añadir otro, en el [`README.md`](README.md) de la raíz.

- **No agregues tu «Co-Authored-By»** ni ninguna otra firma de IA en los commits ni en los pull requests.
- Español en comentarios, mensajes, commits y documentación.
- `arrancar.ps1` se guarda en UTF-8 **con BOM** y CRLF, y tiene que funcionar en PowerShell 5.1 y 7.
- Los `.cmd` solo llevan ASCII.
- Si cambias un `desinstalar.cmd` o `desinstalar.ps1`, ejecuta `probar-desinstalar.ps1`; si cambias cuándo arrancan las tareas de OMNIA,
  `omnia/probar.ps1`.
