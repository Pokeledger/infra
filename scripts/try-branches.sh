#!/usr/bin/env bash
# Teste des branches de service dans une pile ISOLÉE, puis la supprime.
# Usage : ./scripts/try-branches.sh [--keep] [service=branche ...]
#   ex. : ./scripts/try-branches.sh core-api=fix/core-session catalog-sync=fix/catalog-integration
#   Un service sans branche indiquée reste sur celle de repos.txt (develop).
#   --keep : garde la pile allumée après le test (le chemin et la commande de nettoyage sont affichés).
#   CARDEX_API_KEY=... ./scripts/try-branches.sh ... : transmet une clé Cardex à la pile (synchro complète possible).
# Isolation : copie jetable de l'infra, autre nom de projet Docker (donc autre volume de base),
# autres ports (3000x, 5432x...). Ta pile habituelle, ses données et tes clones services/ ne sont
# jamais touchés, et elle peut même rester allumée. Durée : environ 4 minutes (builds Docker).
# Code de sortie : celui du smoke test (0 = tout passe).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="pokeledger-try"
CORE_PORT_TRY=13000
AUTH_PORT_TRY=13001
WAIT_SECONDS=180

keep=0
overrides=()
for arg in "$@"; do
  case "$arg" in
    --keep) keep=1 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *=*) overrides+=("$arg") ;;
    *) echo "Argument inconnu : $arg (voir --help)" >&2; exit 2 ;;
  esac
done

# Un nom de service inconnu est une faute de frappe : on le dit avant de lancer quoi que ce soit.
for o in ${overrides[@]+"${overrides[@]}"}; do
  if ! grep -q "^pokeledger-${o%%=*}[[:space:]]" "$ROOT/repos.txt"; then
    echo "Service inconnu : ${o%%=*} (voir repos.txt, sans le préfixe pokeledger-)" >&2
    exit 2
  fi
done

if ! docker info >/dev/null 2>&1; then
  echo "Docker ne répond pas : lancez Docker Desktop puis recommencez." >&2
  exit 1
fi

work="$(mktemp -d "${TMPDIR:-/tmp}/pokeledger-try.XXXXXX")"
copy="$work/infra"

compose_try() { (cd "$copy" && COMPOSE_PROJECT_NAME="$PROJECT" docker compose --profile '*' "$@"); }

cleanup() {
  if [[ "$keep" == "1" ]]; then
    echo
    echo "Pile gardée. Core : http://localhost:$CORE_PORT_TRY  Auth : http://localhost:$AUTH_PORT_TRY"
    if [[ -n "${CARDEX_API_KEY:-}" ]]; then
      echo "⚠ La clé Cardex reste lisible dans '$copy/.env' jusqu'au nettoyage."
    fi
    echo "Nettoyer : (cd '$copy' && COMPOSE_PROJECT_NAME=$PROJECT docker compose --profile '*' down -v) && rm -rf '$work'"
    return
  fi
  echo "→ nettoyage de la pile isolée ($PROJECT) et de la copie temporaire"
  compose_try down -v >/dev/null 2>&1
  rm -rf "$work"
}
trap cleanup EXIT

branch_for() { # branch_for <nom-du-repo> <branche-par-défaut>
  local o
  for o in ${overrides[@]+"${overrides[@]}"}; do
    if [[ "pokeledger-${o%%=*}" == "$1" ]]; then echo "${o#*=}"; return; fi
  done
  echo "$2"
}

echo "→ copie de l'infra dans $copy"
git clone -q --local "$ROOT" "$copy" || { echo "Copie impossible." >&2; exit 1; }

while read -r name url branch; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  echo "$name $url $(branch_for "$name" "$branch")"
done < "$ROOT/repos.txt" > "$copy/repos.txt"
echo "→ branches testées :"
grep -v '^#' "$copy/repos.txt" | grep -v frontend | awk '{printf "    %-26s %s\n", $1, $3}'

# .env de la copie : exemple + ports décalés (la pile habituelle peut rester allumée).
cp "$copy/.env.example" "$copy/.env"
set_env() { grep -v "^$1=" "$copy/.env" > "$copy/.env.tmp"; echo "$1=$2" >> "$copy/.env.tmp"; mv "$copy/.env.tmp" "$copy/.env"; }
set_env CORE_PORT "$CORE_PORT_TRY"
set_env AUTH_PORT "$AUTH_PORT_TRY"
set_env POSTGRES_PORT 15432
set_env REDIS_PORT 16379
set_env ADMINER_PORT 18080
# Clé Cardex facultative, lue dans l'environnement de l'appelant : écrite seulement dans le .env jetable
# de la copie (supprimé avec elle sauf avec --keep : la clé reste alors lisible dans ce .env tant que la copie existe), jamais affichée ni committée.
if [[ -n "${CARDEX_API_KEY:-}" ]]; then
  set_env CARDEX_API_KEY "$CARDEX_API_KEY"
  echo "→ clé Cardex transmise à la pile de test (non affichée)"
fi

# Repart toujours d'une base neuve, même si un essai précédent a été interrompu.
compose_try down -v >/dev/null 2>&1

echo "→ démarrage (builds Docker, quelques minutes)"
if ! (cd "$copy" && COMPOSE_PROJECT_NAME="$PROJECT" ./start-all.sh --no-front); then
  echo "✗ start-all.sh a échoué : voir ci-dessus (une branche absente ? Docker plein ?)" >&2
  exit 1
fi

echo "→ attente de core-api (au plus ${WAIT_SECONDS}s)"
waited=0
until compose_try ps core-api --format '{{.Status}}' 2>/dev/null | grep -q healthy; do
  if (( waited >= WAIT_SECONDS )); then
    echo "✗ core-api n'est pas devenu sain. Journaux :" >&2
    compose_try logs --no-color --tail 40 core-api core-migrate catalog-migrate >&2
    exit 1
  fi
  sleep 3; waited=$((waited + 3))
done

echo "→ attente d'auth (au plus ${WAIT_SECONDS}s)"
waited=0
until curl -s -f -m 3 -o /dev/null "http://localhost:$AUTH_PORT_TRY/health/live"; do
  if (( waited >= WAIT_SECONDS )); then
    echo "✗ auth ne répond pas sur /health/live. Journaux :" >&2
    compose_try logs --no-color --tail 40 auth >&2
    exit 1
  fi
  sleep 3; waited=$((waited + 3))
done

echo "→ smoke test"
(cd "$copy" && CORE_URL="http://localhost:$CORE_PORT_TRY" AUTH_URL="http://localhost:$AUTH_PORT_TRY" \
  COMPOSE_PROJECT_NAME="$PROJECT" ./scripts/smoke-test.sh)
status=$?
exit "$status"
