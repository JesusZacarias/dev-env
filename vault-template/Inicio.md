# Inicio

Vault creado por dev-env. Organización por carpetas (método PARA):

| Carpeta | Para qué |
|---|---|
| `00 Bandeja` | Todo lo nuevo cae aquí; ordénalo después |
| `10 Proyectos` | Cosas con objetivo y fecha de fin |
| `20 Areas` | Responsabilidades continuas (salud, trabajo, finanzas…) |
| `30 Recursos` | Temas de interés y material de referencia |
| `40 Archivo` | Lo terminado o inactivo |
| `Diario` | Notas diarias (`Ctrl+P` → "Nota diaria") |
| `Plantillas` | Plantillas para notas nuevas |

## Proyectos y Claude
Cada proyecto tiene su carpeta en `10 Proyectos`, con una nota principal y sus decisiones, creadas con las plantillas
`Proyecto` y `Decision`. En Claude Code, `/cargar-contexto` lee la nota del proyecto y `/guardar-decision` añade una decisión.
Enlaza las notas con `[[nombre]]` para verlas conectadas en la vista de grafo.

## Sincronización
El vault es un repo git. Con el plugin **Obsidian Git** se sincroniza solo; desde la terminal:
`git pull` / `git add -A && git commit -m "notas" && git push`.
