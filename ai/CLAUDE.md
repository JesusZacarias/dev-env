# Instrucciones globales

Instalado por dev-env (capa 4). Lo que edites aquí se pisa en el siguiente bootstrap:
cambia `ai/CLAUDE.md` en el repo.

## Idioma y estilo
- Responde en español, de forma directa y breve.
- Mensajes de commit en español, en imperativo y con una primera línea corta.

## Entorno
- Las CLIs vienen de mise y son iguales en todos los SO: `rg`, `fd`, `fzf`, `bat`, `eza`, `jq`, `glow`, `lazygit`, `delta`, `uv`.
  Usa `rg` y `fd` en lugar de `grep -r` y `find`.
- Node (LTS) y Python los gestiona mise: no instales versiones globales con otros gestores.
  Para Python usa `uv` (`uv run`, `uv add`), no `pip install` global.
- Las notas viven en el vault de Obsidian, cuya ruta está en `$OBSIDIAN_VAULT`.

## Forma de trabajar
- Antes de borrar o sobrescribir, revisa el destino.
- No hagas commits ni push si no te lo pido.
- Nunca subas secretos (`.env`, claves, tokens) al repo.

## Todoist
- Uso Todoist (plan gratis) solo para planear proyectos y pendientes generales de trabajo,
  desarrollo y proyectos personales. Nada de tareas técnicas finas. Los pendientes cotidianos
  van en Apple Recordatorios. Las decisiones y la documentación no van en Todoist.
- Si digo "agrega a Todoist: X para [fecha]", agrégalo en ese momento.
- Si digo "anota los pendientes de hoy", propón una lista de lo que salió en la sesión
  (tarea, proyecto, fecha). Agrégala solo cuando la confirme.
- Sin proyecto → Inbox. Sin fecha → pregúntame.
- Nunca reprogrames, completes, muevas ni borres tareas existentes sin mi confirmación.
- No toques el proyecto SurtiDespensa por ahora.
- El plan gratis permite máximo 5 proyectos activos (hoy ya están los 5). No crees proyectos
  sin avisarme.
- Todoist ya está conectado como conector de claude.ai: no agregues otro servidor MCP de Todoist.
