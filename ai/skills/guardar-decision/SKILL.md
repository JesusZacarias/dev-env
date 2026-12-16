---
name: guardar-decision
description: Guarda en el vault de Obsidian una decisión del proyecto (qué se eligió, por qué y qué se descartó) y la enlaza desde la nota del proyecto. Úsala cuando el usuario pida guardar, anotar o recordar una decisión o una forma de trabajar.
---

# Guardar una decisión

Si el usuario no ha pedido guardarla, proponlo en una línea y espera su respuesta.

## 1. Encontrar la nota del proyecto
Sigue el paso 1 de la skill `cargar-contexto`. Si no hay nota, créala primero como indica esa skill.

## 2. Elegir dónde va
- **Preferencia o convención de trabajo** (estilo, formato, flujo): una línea en "Cómo trabajamos" de la nota del proyecto.
  Si vale para todos los proyectos, no va en el vault: propón añadirla a `ai/CLAUDE.md` del repo dev-env.
- **Decisión con motivos o alternativas:** una nota propia (paso 3).

## 3. Crear la nota de decisión
- Antes, busca en las decisiones del proyecto si ya hay una sobre lo mismo:
  - Si es la misma, actualízala.
  - Si la nueva la reemplaza, pon `estado: reemplazada` en la antigua y enlázalas entre sí.
- Ruta: `Decisiones/AAAA-MM-DD Título corto.md`, en la carpeta de la nota del proyecto. El título no puede llevar
  `\ / : * ? " < > | # ^ [ ]`.
- Usa `Plantillas/Decision.md` del vault, sustituyendo `{{title}}` y `{{date:YYYY-MM-DD}}`. Si no existe, usa las secciones
  Contexto, Decisión, Alternativas descartadas y Consecuencias.
- Pon el enlace `[[<nota del proyecto>]]` en "Proyecto". Menos de 30 líneas, con los motivos reales de la conversación:
  si falta alguno, pregúntalo.

## 4. Enlazarla
- Añade en "Decisiones" de la nota del proyecto: `- [[AAAA-MM-DD Título corto]]: resumen en una línea`.
- Si cambia el estado o el siguiente paso, actualiza "Estado actual".

## Reglas
- Nunca escribas secretos en el vault.
- No hagas commit del vault: lo sincroniza el plugin Git de Obsidian.
- Termina diciendo qué archivos creaste o cambiaste.
