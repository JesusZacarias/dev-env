#!/usr/bin/env bash
# ci/lint.sh — Revisa los scripts de bash. Necesita shellcheck:  mise x shellcheck@0.12.0 -- bash ci/lint.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

files="bootstrap.sh doctor.sh ci/lint.sh $(echo lib/*.sh packages/repos/*.sh)"
for f in $files; do bash -n "$f"; done
# shellcheck disable=SC2086
shellcheck -S warning $files

# Un solo CRLF rompe bash en Linux y macOS.
if grep -l $'\r' $files; then echo "✖ Estos archivos deben tener finales de línea LF."; exit 1; fi
echo "✔ bash: sin problemas"
