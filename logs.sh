#!/usr/bin/env bash
# Usage : ./logs.sh [service]     ex. ./logs.sh core-api
# Suit les logs (Ctrl+C pour quitter).
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile '*' logs -f "$@"
