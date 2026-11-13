#!/usr/bin/env bash
# Usage : ./status.sh
# Affiche l'état de tous les services (tous profils).
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile '*' ps
