---
name: cargar-contexto
description: Carga el contexto del proyecto actual desde su nota en el vault de Obsidian, o crea la nota si no existe. Úsala al empezar o retomar un proyecto, o cuando el usuario pida "ponte al día", "carga el contexto" o pregunte en qué se quedó el trabajo.
---

# Cargar el contexto de un proyecto

Objetivo: saber en qué está el proyecto leyendo lo mínimo. No leas el vault entero.

## 1. Encontrar la nota
- Vault: `$OBSIDIAN_VAULT`. Si la variable no existe o la carpeta no está, díselo al usuario y para.
- Identifica el proyecto: `git remote get-url origin` y el nombre de la carpeta raíz del repo.
- Busca la nota en `10 Proyectos/`, en este orden:
  1. La que tenga en el campo `repo` la misma URL. Compárala sin `.git` final, y trata igual
     `https://host/usuario/repo` y `git@host:usuario/repo`.
  2. `10 Proyectos/<nombre>/<nombre>.md` o `10 Proyectos/<nombre>.md`.
- Si hay varias candidatas, pregunta cuál es.

## 2. Leer
- Lee sólo la nota principal.
- Abre una nota enlazada (`[[...]]`) sólo si la tarea actual la necesita. `[[X]]` es el archivo `X.md` en cualquier
  carpeta del vault: localízalo con `fd`.
- La nota puede estar desfasada: si contradice al código, manda el código. Avisa de la diferencia.

## 3. Responder
En 5 líneas como máximo: qué es, en qué punto está, siguiente paso y preferencias de trabajo que vas a aplicar.

## Si no hay nota
1. Propón crearla en `10 Proyectos/<nombre>/<nombre>.md` y espera a que el usuario acepte.
2. Usa la plantilla `Plantillas/Proyecto.md` del vault. Sustituye `{{title}}` por el nombre y `{{date:YYYY-MM-DD}}`
   por la fecha de hoy, y pon en `repo` la URL de `origin`, sin usuario ni token si los lleva.
3. Rellena sólo lo que puedas comprobar en el README, el `CLAUDE.md` y el código. Lo demás, déjalo vacío: no lo inventes.

## Reglas
- No copies en la nota lo que ya está en el repo: enlázalo o cita la ruta.
- Nunca escribas secretos en el vault.
- No hagas commit del vault: lo sincroniza el plugin Git de Obsidian.
