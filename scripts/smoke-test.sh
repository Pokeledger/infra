#!/usr/bin/env bash
# Parcours minimal de bout en bout sur une pile DÉJÀ démarrée : Auth -> Core -> base.
# Usage : ./scripts/smoke-test.sh
#   CORE_URL (défaut http://localhost:3000) et AUTH_URL (défaut http://localhost:3001)
#   changent les adresses ; COMPOSE_PROJECT_NAME vise une autre pile (voir try-branches.sh).
# Écrit un compte « smoke… » et une carte « smoke-card-1 » dans la base de la pile testée :
# à lancer sur une pile de développement, jamais sur des données qu'on veut garder.
# Code de sortie : 0 si tout passe, 1 sinon.
set -uo pipefail
cd "$(dirname "$0")/.."

CORE="${CORE_URL:-http://localhost:3000}"
AUTH="${AUTH_URL:-http://localhost:3001}"
JSON='content-type: application/json'
failed=0
CODE=""
BODY=""

# call <curl args...> : remplit CODE (statut HTTP) et BODY (corps de la réponse)
call() {
  local out
  out=$(curl -s -m 20 -w $'\n%{http_code}' "$@") || out=$'\n000'
  CODE=${out##*$'\n'}
  BODY=${out%$'\n'*}
}

# check <libellé> <attendu> : compare CODE à l'attendu
check() {
  if [[ "$CODE" == "$2" ]]; then
    echo "✓ $1 ($CODE)"
  else
    echo "✗ $1 : attendu $2, obtenu $CODE"
    failed=1
  fi
}

# Les routes suivantes dépendent d'une valeur de l'étape précédente : on s'arrête net si elle manque.
need() {
  if [[ -z "$2" ]]; then
    echo "✗ $1 : valeur introuvable, arrêt du test"
    exit 1
  fi
}

# Premier "id" fait de chiffres, avec ou sans guillemets (Core renvoie l'id d'une possession en texte,
# celui d'un classeur en nombre), que le JSON soit compact ou indenté.
first_id() { printf '%s' "$BODY" | grep -oE '"id": *"?[0-9]+' | head -n 1 | grep -oE '[0-9]+'; }

call "$CORE/collection/items";                                                            check "Core refuse une requête sans jeton" 401

user="smoke$(date +%s)"
# Mot de passe de test aléatoire à chaque essai (jamais écrit dans le source), envoyé par stdin (-d @-).
password="Mdp-$(openssl rand -hex 12)-Aa1"
call -X POST "$AUTH/auth/register" -H "$JSON" \
  -d @- <<<"{\"username\":\"$user\",\"email\":\"$user@example.com\",\"password\":\"$password\"}"; check "Inscription" 201
call -X POST "$AUTH/auth/login" -H "$JSON" -d @- <<<"{\"identifier\":\"$user\",\"password\":\"$password\"}"; check "Connexion" 200
token=$(printf '%s' "$BODY" | sed -n -E 's/.*"token":"([^"]+)".*/\1/p')
need "Jeton de connexion" "$token"
AUTHZ="Authorization: Bearer $token"

call -H "$AUTHZ" "$CORE/collection/items";                                                check "Core accepte le jeton d'Auth" 200
call -H "Authorization: Bearer jeton-bidon-jeton-bidon-123" "$CORE/collection/items";     check "Core refuse un faux jeton" 401

# Le catalogue est vide tant qu'aucune synchro Cardex n'a tourné : on y pose une carte de test.
if docker compose exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -q -U "$POSTGRES_USER" -d "$POSTGRES_DB"' >/dev/null <<'SQL'
insert into catalog.sets(id, name, series, total) values ('smoke-set', 'Set de test', 'Test', 1) on conflict do nothing;
insert into catalog.cards(id, provider_id, "setId", name, collection_number, status)
  values ('smoke-card-1', 'smoke-card-1', 'smoke-set', 'Carte de test', '1', 'active') on conflict do nothing;
SQL
then
  echo "✓ Carte de test posée dans le catalogue"
else
  echo "✗ Carte de test : l'écriture dans la base a échoué (pile démarrée ? COMPOSE_PROJECT_NAME ?)"
  exit 1
fi

call -X POST "$CORE/collection/items" -H "$AUTHZ" -H "$JSON" -d '{"cardId":"smoke-card-1","finish":"normal","quantity":2}'; check "Ajout d'une carte à l'inventaire" 201
item=$(first_id); need "Identifiant de la possession" "$item"
call -X POST "$CORE/binders" -H "$AUTHZ" -H "$JSON" -d '{"name":"Classeur de test","complete":false}';                  check "Création d'un classeur" 201
binder=$(first_id); need "Identifiant du classeur" "$binder"
call -X POST "$CORE/binders/$binder/items" -H "$AUTHZ" -H "$JSON" -d "{\"itemId\":$item}";                              check "Carte liée au classeur" 201
call -X PUT "$CORE/binders/$binder/items/$item" -H "$AUTHZ" -H "$JSON" -d '{"position":3}';                             check "Déplacement dans le classeur" 200
call -X DELETE "$CORE/binders/$binder/items/$item" -H "$AUTHZ";                                                         check "Retrait du lien" 200
call -X PUT "$CORE/binders/$binder/items/$item" -H "$AUTHZ" -H "$JSON" -d '{"position":1}';                             check "Déplacer un lien disparu donne 404 (pas 500)" 404

call -X POST "$AUTH/auth/logout" -H "$AUTHZ";                                                                           check "Déconnexion" 204
call -H "$AUTHZ" "$CORE/collection/items";                                                                              check "Le jeton ne marche plus après la déconnexion" 401

if [[ "$failed" == "0" ]]; then
  echo "== SMOKE TEST OK =="
else
  echo "== SMOKE TEST ÉCHOUÉ : voir les lignes ✗ ci-dessus (./logs.sh <service> pour les détails) =="
fi
exit "$failed"
