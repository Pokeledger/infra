#!/usr/bin/env bash

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  echo "Utilisation : source ./scripts/auth.sh" >&2
  exit 1
fi

_pokeledger_auth() {
  local choice username email password payload response status body token
  local auth_url="${AUTH_URL:-http://localhost:3001}"

  if [[ $- == *x* ]]; then
    echo "Désactivez le mode trace (set +x) avant de saisir un mot de passe." >&2
    return 1
  fi
  unset TOKEN
  if ! command -v curl >/dev/null || ! command -v python3 >/dev/null; then
    echo "Ce script nécessite curl et python3." >&2
    return 1
  fi

  echo "1) Créer un compte et se connecter"
  echo "2) Se connecter"
  read -r -p "Choix : " choice || return 1
  if [[ "$choice" != 1 && "$choice" != 2 ]]; then
    echo "Choix invalide." >&2
    return 1
  fi
  read -r -p "Username : " username || return 1
  if [[ "$choice" == 1 ]]; then
    read -r -p "Courriel : " email || return 1
  fi
  read -r -s -p "Mot de passe : " password || return 1
  echo

  if [[ "$choice" == 1 ]]; then
    payload=$(printf '%s\n' "$username" "$email" "$password" |
      python3 -c 'import json,sys; u,e,p=sys.stdin.read().splitlines(); print(json.dumps({"username":u,"email":e,"password":p}))') || return 1
    if ! response=$(curl -sS --max-time 20 -w $'\n%{http_code}' \
      -H 'Content-Type: application/json' --data-binary @- \
      "${auth_url%/}/auth/register" <<< "$payload"); then
      echo "Impossible de joindre Auth." >&2
      return 1
    fi
    status=${response##*$'\n'}
    if [[ "$status" != 201 ]]; then
      echo "Inscription refusée (HTTP $status)." >&2
      return 1
    fi
    echo "Compte créé."
  fi

  payload=$(printf '%s\n' "$username" "$password" |
    python3 -c 'import json,sys; u,p=sys.stdin.read().splitlines(); print(json.dumps({"identifier":u,"password":p}))') || return 1
  if ! response=$(curl -sS --max-time 20 -w $'\n%{http_code}' \
    -H 'Content-Type: application/json' --data-binary @- \
    "${auth_url%/}/auth/login" <<< "$payload"); then
    echo "Impossible de joindre Auth." >&2
    return 1
  fi
  status=${response##*$'\n'}
  body=${response%$'\n'*}
  if [[ "$status" != 200 ]]; then
    echo "Connexion refusée (HTTP $status)." >&2
    return 1
  fi
  if ! token=$(printf '%s' "$body" | python3 -c '
import json, re, sys
try:
    token = json.load(sys.stdin)["token"]
    if not isinstance(token, str) or not re.fullmatch(r"[A-Za-z0-9_-]+", token):
        raise ValueError()
    print(token)
except (ValueError, KeyError, TypeError):
    sys.exit(1)
'); then
    echo "Réponse de connexion invalide : jeton absent ou malformé." >&2
    return 1
  fi

  TOKEN=$token
  echo "Connexion réussie : le jeton est disponible dans \$TOKEN pour ce terminal."
}

if _pokeledger_auth; then
  unset -f _pokeledger_auth
  return 0
else
  unset -f _pokeledger_auth
  return 1
fi
