#!/usr/bin/env bash
# Install a pinned MetricFlow sidecar and print its path.
#
# Why this exists: dbt bundles its own sidecar, pinned in the binary. Today that
# pin is 0.5.7 (released 2026-11-24), which predates ai-platform#194 — "make a
# calculation's row-level window a column of its dataset". Without #194 the
# `customer_order_number` calculation fails with "GROUP BY clause cannot contain
# window functions", and the orders_daily rollup can't build.
#
# #194 shipped in sidecar 0.5.8 on 2026-11-30. `DBT_METRICFLOW_SERVER` points dbt
# at a different sidecar, so this script installs 0.5.8 into a local venv and
# prints its path:
#
#   export DBT_METRICFLOW_SERVER="$(scripts/sidecar.sh --path)"
#   dbt build
#
# Delete this script once dbt's own pin reaches 0.5.8 or later.
set -euo pipefail

SIDECAR_VERSION="0.5.8"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV="$ROOT/.sidecar"

log() { [ "${1:-}" = "--path" ] || return 0; }
quiet=false
[ "${1:-}" = "--path" ] && quiet=true

say() { $quiet || echo "$@" >&2; }

if [ ! -d "$VENV" ] || ! "$VENV/bin/python" -c "
import metricflow_sql_sidecar as m
from importlib.metadata import version
import sys
sys.exit(0 if version('metricflow-sql-sidecar') == '$SIDECAR_VERSION' else 1)
" 2>/dev/null; then
  say "Installing metricflow-sql-sidecar==$SIDECAR_VERSION into .sidecar/ ..."
  rm -rf "$VENV"
  if command -v uv >/dev/null 2>&1; then
    uv venv -q "$VENV"
    uv pip install -q --python "$VENV/bin/python" "metricflow-sql-sidecar==$SIDECAR_VERSION"
  else
    python3 -m venv "$VENV"
    "$VENV/bin/python" -m pip install -q --upgrade pip
    "$VENV/bin/python" -m pip install -q "metricflow-sql-sidecar==$SIDECAR_VERSION"
  fi
fi

BIN="$("$VENV/bin/python" -c "
import metricflow_sql_sidecar, pathlib
print(pathlib.Path(metricflow_sql_sidecar.__file__).parent / 'bin' / 'metricflow-serve')
")"
chmod +x "$BIN"

if $quiet; then
  echo "$BIN"
else
  echo "metricflow-sql-sidecar $SIDECAR_VERSION installed."
  echo
  echo "  export DBT_METRICFLOW_SERVER=\"\$(scripts/sidecar.sh --path)\""
  echo
  echo "Path: $BIN"
fi
