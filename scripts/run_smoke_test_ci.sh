#!/usr/bin/env bash
# Пробует MATLAB/Octave, иначе — статическую проверку (exit 0 при успехе).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if command -v matlab >/dev/null 2>&1; then
  matlab -batch "run_smoke_test"
  exit $?
fi

if command -v octave >/dev/null 2>&1; then
  octave --quiet --eval "run_smoke_test"
  exit $?
fi

exec python3 "$ROOT/tools/run_smoke_test_static.py"