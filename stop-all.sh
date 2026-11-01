#!/usr/bin/env bash
# Usage : ./stop-all.sh
# Arrête tous les services (profils compris). Les données Postgres sont conservées.
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile '*' down
