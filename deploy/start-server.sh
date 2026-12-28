#!/usr/bin/env bash
# Inicia o servidor dedicado FUGA lendo /opt/fuga/fuga.env (ou o arquivo em $1).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${1:-$DIR/fuga.env}"
BIN="${FUGA_BIN:-$DIR/fuga-server.x86_64}"

if [[ ! -x "$BIN" ]]; then
  echo "[FUGA] Binário não encontrado ou sem permissão: $BIN" >&2
  exit 1
fi

if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
else
  echo "[FUGA] Aviso: $ENV_FILE não encontrado; usando apenas variáveis do ambiente." >&2
fi

exec "$BIN" --headless -- --server
