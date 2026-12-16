---
name: diagnosticar
description: Diagnostica y arregla un fallo del bootstrap o del doctor de dev-env. Úsala cuando el bootstrap termine con error, el doctor muestre ✖ o algo de una capa (paquetes, mise, chezmoi, Claude Code, vault) no funcione tras instalar.
---

# Diagnosticar un fallo de dev-env

Sigue estos pasos en orden. No ejecutes el bootstrap real sin permiso del usuario: `--dry-run` y doctor sí.

## 1. Reunir datos
- SO: `uname -s` (Linux/macOS) o `$PSVersionTable` (Windows). Distro: `/etc/os-release`.
- Último log: el archivo más reciente de `~/.dev-env/logs/`. Lee desde el primer `[ERROR]`
  hacia atrás hasta el último `[STEP]`: así sabes qué paso falló y qué comando lo hizo fallar.
- Estado actual: `./doctor.sh` o `.\doctor.ps1` (añade `--offline` / `-Offline` si no hay red).
- Cambios locales en el repo: `git status`, `git log --oneline -5`.

## 2. Localizar la causa
- Busca el código del paso en `lib/` (el nombre del paso del log coincide con su función):
  paquetes → `lib/packages.*`, mise → `lib/mise.*`, chezmoi → `lib/dotfiles.*`,
  Claude Code → `lib/claude.*`, vault → `lib/vault.*`.
- Reproduce el comando que falló de forma aislada, si es seguro (sólo lectura o con dry-run).
- Revisa la tabla "Problemas conocidos" de `docs/MANUAL.md`, sección 8.
- Si el fallo depende del SO (nombre de paquete, repo de terceros, ruta), comprueba el nombre real con
  `apt-cache policy`, `dnf info`, `brew info` o `winget show` antes de cambiarlo.

## 3. Explicar y proponer
Dile al usuario, en pocas líneas: qué paso falló, la causa y el arreglo que propones (archivo y cambio).
Si el arreglo es sólo de su máquina (credenciales, una terminal nueva, el PATH), dale el comando para que lo ejecute él.

## 4. Arreglar en el repo
- Corrige `lib/` o `packages/` respetando las reglas de `CLAUDE.md` (bash 3.2, BOM+CRLF en .ps1, dry-run,
  respaldos). Si tocas la versión .sh, revisa si la .ps1 necesita el mismo arreglo, y al revés.
- Verifica: `bash -n` en los .sh modificados y `--dry-run` / `-DryRun` del bootstrap.
- Pide permiso y vuelve a ejecutar el bootstrap real; al final, doctor.
- Si confirmaste algo marcado `TODO: verificar en <SO>`, quita el TODO.
- Si el problema puede repetirse, añádelo a "Problemas conocidos" en `docs/MANUAL.md`.
- Propón el commit (en español) y no hagas push sin permiso.
