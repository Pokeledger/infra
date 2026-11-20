#!/usr/bin/env bash
# Usage : ./start-all.sh [--flush] [--no-front]
#   (sans option)  démarre tous les services dont le repo est prêt (Dockerfile présent)
#   --flush        après le build, supprime les clones de services/ devenus inutiles
#   --no-front     ne clone pas et ne démarre pas pokeledger-frontend (le reste démarre normalement)
set -euo pipefail
cd "$(dirname "$0")"

flush=0
no_front=0
for arg in "$@"; do
  case "$arg" in
    --flush) flush=1 ;;
    --no-front) no_front=1 ;;
    -h|--help) sed -n '2,5p' "$0"; exit 0 ;;
    *) echo "Option inconnue : $arg (voir --help)" >&2; exit 2 ;;
  esac
done

if [[ ! -f .env ]]; then
  cp .env.example .env
  echo "→ .env créé depuis .env.example (pensez à changer les secrets)"
fi

# NO_FRONT=1 : sync-repos.sh saute pokeledger-frontend
NO_FRONT="$no_front" ./scripts/sync-repos.sh

if [[ ! -f services/pokeledger-core-api/Dockerfile ]]; then
  echo "✗ pokeledger-core-api absent ou sans Dockerfile : démarrage impossible." >&2
  exit 1
fi

# catalog-migrate (cible Docker `migrate`) tourne toujours : Core a besoin des tables du catalogue.
if [[ ! -f services/pokeledger-catalog-sync/Dockerfile ]]; then
  echo "✗ pokeledger-catalog-sync absent ou sans Dockerfile : les migrations du catalogue sont impossibles." >&2
  exit 1
fi

profiles=()
add() { # add <profil-compose> <repo>
  if [[ -f "services/$2/Dockerfile" ]]; then
    profiles+=(--profile "$1"); echo "✓ $2 prêt (profil $1)"
  else
    echo "– $2 ignoré (repo absent, vide ou sans Dockerfile)"
  fi
}
add auth pokeledger-auth
add workers pokeledger-catalog-sync
add admin pokeledger-admin
if [[ -f services/pokeledger-admin/Dockerfile ]]; then
  if [[ ! -f services/pokeledger-auth/Dockerfile ]]; then
    echo "✗ Le portail admin nécessite Auth." >&2
    exit 1
  fi
  # Clé locale persistante, jamais affichée et jamais versionnée.
  if [[ -z "${ADMIN_SESSION_KEY:-}" ]] && ! grep -Eq '^ADMIN_SESSION_KEY=[a-fA-F0-9]{64}$' .env; then
    command -v openssl >/dev/null || { echo "✗ openssl requis pour générer ADMIN_SESSION_KEY" >&2; exit 1; }
    portal_key="$(openssl rand -hex 32)"
    printf '\nADMIN_SESSION_KEY=%s\n' "$portal_key" >> .env
    unset portal_key
    echo "✓ Clé du portail générée dans .env (non affichée)"
  fi
fi
# Le frontend (app Android) n'est pas un service Docker : jamais de `add`, seulement un message.
if [[ "$no_front" == "1" ]]; then
  echo "– pokeledger-frontend ignoré (--no-front)"
else
  echo "– pokeledger-frontend : app Android, non démarrée par Docker"
fi

# ${profiles[@]+...} : tableau vide sans erreur (bash 3.2 de macOS)
docker compose ${profiles[@]+"${profiles[@]}"} up --build -d

if [[ "$flush" == "1" ]]; then
  ./scripts/flush-repos.sh
fi
