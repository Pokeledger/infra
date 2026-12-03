#!/usr/bin/env bash
# Usage : sudo ./deployer.sh <core-api|auth|catalog-sync> <version>      ex. sudo ./deployer.sh core-api v0.3.3
# Le code de cette version doit déjà être dans services/pokeledger-<service>.
# core-api et auth : sans coupure, par paliers, avec retour en arrière automatique.
# catalog-sync : n'est pas ouvert sur Internet, simple remplacement.
set -euo pipefail
cd "$(dirname "$0")"

SERVICE="${1:?service : core-api, auth ou catalog-sync}"
VERSION="${2:?version, ex. v0.3.3}"
PALIERS="${PALIERS:-5 25 50 100}"
OBSERVATION="${OBSERVATION:-300}"   # secondes à regarder chaque palier
INTERVALLE="${INTERVALLE:-15}"      # secondes entre deux contrôles
SEUIL="${SEUIL:-1}"                 # % de demandes ratées toléré
ESSAIS="${ESSAIS:-200}"             # demandes d'essai envoyées à chaque contrôle

dire() { echo "> $*"; }
dc() { docker compose "$@"; }
caddy() { dc exec -T caddy "$@" </dev/null; }

noter_version() {
  [ -f DEPLOYED_VERSIONS ] || return 0
  sed -i.avant "s/^$SERVICE .*/$SERVICE $VERSION/" DEPLOYED_VERSIONS && rm -f DEPLOYED_VERSIONS.avant
}

migrer_catalogue() {
  dc build catalog-migrate
  dc run --rm catalog-migrate </dev/null
}

case "$SERVICE" in
  catalog-sync)
    migrer_catalogue
    dc build catalog-sync
    dc up -d --no-deps catalog-sync
    noter_version
    dire "catalog-sync $VERSION est en service"
    exit 0 ;;
  core-api) DOSSIER=core; PORT="${PORT_CORE:-8001}"; CHEMIN=/sets ;;
  auth)     DOSSIER=auth; PORT="${PORT_AUTH:-8002}"; CHEMIN=/health/ready ;;
  *) echo "service inconnu : $SERVICE" >&2; exit 2 ;;
esac

# 1. Un seul déploiement à la fois (mkdir échoue si le dossier existe déjà).
caddy mkdir /drapeaux/verrou 2>/dev/null || { dire "un autre déploiement est en cours, j'arrête"; exit 1; }
trap 'caddy rmdir /drapeaux/verrou' EXIT
caddy sh -c "mkdir -p /drapeaux/$DOSSIER/jeton /drapeaux/$DOSSIER/tirage; [ -f /drapeaux/$DOSSIER/actif ] || echo bleu > /drapeaux/$DOSSIER/actif"

ACTIF=$(caddy cat "/drapeaux/$DOSSIER/actif")
if [ "$ACTIF" = bleu ]; then
  NOUVEAU=vert; PLACE_ANCIENNE=$SERVICE; PLACE_NOUVELLE=$SERVICE-vert; LETTRE=A
else
  NOUVEAU=bleu; PLACE_ANCIENNE=$SERVICE-vert; PLACE_NOUVELLE=$SERVICE; LETTRE=-
fi

# Pose les drapeaux pour envoyer $1 % des demandes vers la NOUVELLE place.
palier() {
  local vert=$1
  [ "$NOUVEAU" = vert ] || vert=$((100 - $1))
  dc exec -T caddy sh -s -- "/drapeaux/$DOSSIER" "$(( (vert * 64 + 50) / 100 ))" "$(( (vert * 256 + 50) / 100 ))" <<'DANS_CADDY'
i=0
for c in A B C D E F G H I J K L M N O P Q R S T U V W X Y Z a b c d e f g h i j k l m n o p q r s t u v w x y z 0 1 2 3 4 5 6 7 8 9 _ -; do
  if [ "$i" -lt "$2" ]; then : > "$1/jeton/$c"; else rm -f "$1/jeton/$c"; fi
  i=$((i + 1))
done
i=0
while [ "$i" -lt 256 ]; do
  f="$1/tirage/$(printf '%02x' "$i")"
  if [ "$i" -lt "$3" ]; then : > "$f"; else rm -f "$f"; fi
  i=$((i + 1))
done
DANS_CADDY
}

# 2. Filet de sécurité : tant que ce n'est pas fini (échec, Ctrl+C), on revient à l'ancienne.
REUSSI=non
finir() {
  if [ "$REUSSI" = non ]; then
    dire "RETOUR EN ARRIÈRE : tout le monde revient sur $PLACE_ANCIENNE"
    palier 0
    dc stop "$PLACE_NOUVELLE" >/dev/null 2>&1 || true
  fi
  caddy rmdir /drapeaux/verrou
}
trap finir EXIT
palier 0

# 3. Construire la nouvelle version, préparer la base, la démarrer à côté et attendre qu'elle soit en santé.
dire "construction de $SERVICE $VERSION dans la place $NOUVEAU"
dc build "$PLACE_NOUVELLE" || { dire "la construction a échoué"; exit 1; }
if [ "$SERVICE" = core-api ]; then
  # La base est partagée : une migration doit seulement AJOUTER, sinon l'ancienne version casse.
  migrer_catalogue
  dc build core-migrate
  dc run --rm --no-deps core-migrate </dev/null
fi
dc up -d --no-deps --force-recreate --wait --wait-timeout 120 "$PLACE_NOUVELLE" \
  || { dire "$VERSION n'est pas en santé : personne ne l'a vue"; dc logs --tail 30 "$PLACE_NOUVELLE"; exit 1; }

# 4. Monter palier par palier.
for P in $PALIERS; do
  palier "$P"
  dire "palier $P % : je regarde pendant $OBSERVATION s"
  sleep 1
  DEBUT=$(date +%s)
  DEPUIS=$DEBUT                     # début de la tranche qu'on va juger
  while :; do
    python3 surveiller.py essais "$ESSAIS" "$LETTRE" "http://127.0.0.1:$PORT$CHEMIN"
    sleep "$INTERVALLE"
    MAINTENANT=$(date +%s)          # noté AVANT de lire, pour ne rien sauter entre deux tranches
    if ! BILAN=$(dc logs caddy --no-log-prefix --since "$DEPUIS" | python3 surveiller.py juger "$PLACE_NOUVELLE" "$SEUIL"); then
      dire "palier $P % refusé : $BILAN"
      dc logs --tail 30 "$PLACE_NOUVELLE"
      exit 1
    fi
    DEPUIS=$MAINTENANT
    [ $(( MAINTENANT - DEBUT )) -lt "$OBSERVATION" ] || break
  done
  dire "palier $P % accepté : $BILAN"
done

# 5. Fini : tout le monde sur la nouvelle, puis on éteint l'ancienne.
palier 100
caddy sh -c "echo $NOUVEAU > /drapeaux/$DOSSIER/actif"
REUSSI=oui
dc stop "$PLACE_ANCIENNE" >/dev/null 2>&1
noter_version
dire "$SERVICE $VERSION est en service (place $NOUVEAU)"
