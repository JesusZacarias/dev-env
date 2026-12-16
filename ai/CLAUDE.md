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
