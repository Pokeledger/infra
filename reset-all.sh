#!/usr/bin/env bash
# Usage : ./reset-all.sh [--yes]
# ⚠ Arrête tout ET EFFACE la base Postgres locale (l'init SQL sera rejouée au prochain start-all).
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" != "--yes" ]]; then
  read -r -p "Cela efface TOUTES les données locales. Taper 'oui' pour continuer : " rep
  [[ "$rep" == "oui" ]] || { echo "Annulé."; exit 1; }
fi
docker compose --profile '*' down -v
