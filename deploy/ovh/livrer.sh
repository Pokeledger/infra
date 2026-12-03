#!/usr/bin/env bash
# Lancé par la pipeline Bitbucket « deployer », sur le serveur. Met en ligne les versions étiquetées de main.
# Ordre : tout récupérer, sauvegarder la base, poser les fichiers d'infra, déployer service par service.
set -euo pipefail

INFRA="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="${DEST:-/opt/pokeledger}"
DEPOTS="${DEPOTS:-git@ssh.bitbucket.org:cstjean}"
CLES="${CLES:-$HOME/.ssh}"             # une clé de lecture par dépôt : $CLES/pokeledger-<service>
SUDO="${SUDO-sudo}"
MODE="${MODE:-manuel}"                  # auto : lancement programmé, qui attend au lieu d'échouer
DEPLOYEUR="${DEPLOYEUR:-./deployer.sh}"
SAUVEGARDE="${SAUVEGARDE:-env BACKUP_DIR=/var/backups/pokeledger BACKUP_KEEP_DAYS=7 ./scripts/backup-db.sh}"
SERVICES="catalog-sync core-api auth"  # dans cet ordre
# fichier du dépôt:emplacement sur le serveur
FICHIERS="docker-compose.yml:docker-compose.yml
deploy/ovh/docker-compose.override.yml:docker-compose.override.yml
deploy/ovh/Caddyfile:caddy/Caddyfile
deploy/ovh/deployer.sh:deployer.sh
deploy/ovh/surveiller.py:surveiller.py
scripts/backup-db.sh:scripts/backup-db.sh"

dire() { echo "> $*"; }
refuser() { echo "ERREUR : $*" >&2; exit 1; }
dc() { $SUDO docker compose "$@" </dev/null; }
noter_echec() { echo "$1" | $SUDO tee -a "$DEST/ECHECS" >/dev/null; }
# En automatique, une version qui a déjà échoué ne repart pas toute seule : le bouton « deployer » réessaie.
deja_echoue() {
  [ "$MODE" = auto ] && grep -qxF "$1" "$DEST/ECHECS" 2>/dev/null || return 1
  dire "$1 a déjà échoué : je ne réessaie pas seul (bouton « deployer » pour réessayer)"
}

[ "${BITBUCKET_BRANCH:-main}" = main ] || refuser "le déploiement se lance seulement depuis main"
if [ -z "${VERSION_INFRA:-}" ]; then
  git -C "$INFRA" fetch -q --tags origin 2>/dev/null || true
  VERSION_INFRA=$(git -C "$INFRA" tag --points-at HEAD --list 'v*' | sort -V | tail -1)
  VERSION_INFRA="${VERSION_INFRA:-$(git -C "$INFRA" rev-parse --short HEAD)}"
fi

TRAVAIL=$(mktemp -d)
trap 'rm -rf "$TRAVAIL"' EXIT

# 1. Récupérer le code. Rien ne change sur le serveur tant que tout n'est pas là.
A_DEPLOYER=""
for s in $SERVICES; do
  unset GIT_SSH_COMMAND               # jamais la clé du service précédent
  cle="$CLES/pokeledger-$s"
  [ ! -f "$cle" ] || export GIT_SSH_COMMAND="ssh -i $cle -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
  git clone -q --branch main "$DEPOTS/pokeledger-$s.git" "$TRAVAIL/$s" || refuser "impossible de récupérer pokeledger-$s"
  version=$(git -C "$TRAVAIL/$s" tag --points-at HEAD --list 'v*' | sort -V | tail -1)
  if [ -z "$version" ]; then
    [ "$MODE" = auto ] || refuser "main de pokeledger-$s n'a pas d'étiquette de version"
    dire "main de pokeledger-$s n'a pas encore d'étiquette : j’attends"
    exit 0
  fi
  if grep -qx "$s $version" "$DEST/DEPLOYED_VERSIONS"; then
    dire "$s $version est déjà en service"
  else
    ! deja_echoue "$s $version" || exit 0   # on s'arrête là : les services suivants en dépendent
    dire "$s : $version à mettre en ligne"
    A_DEPLOYER="$A_DEPLOYER $s:$version"
  fi
done

cd "$DEST"

nouveaux_fichiers=non
for paire in $FICHIERS; do
  cmp -s "$INFRA/${paire%%:*}" "${paire#*:}" || nouveaux_fichiers=oui
done
if [ -z "$A_DEPLOYER" ] && [ "$nouveaux_fichiers" = non ] && grep -qxF "infra $VERSION_INFRA" DEPLOYED_VERSIONS; then
  dire "rien de nouveau"
  exit 0
fi
! deja_echoue "infra $VERSION_INFRA" || exit 0

# 2. Sauvegarder la base (le script de sauvegarde de cette version, posé à côté de l'ancien).
$SUDO mkdir -p scripts caddy services.avant
[ ! -f "$INFRA/scripts/backup-db.sh" ] || $SUDO cp "$INFRA/scripts/backup-db.sh" scripts/backup-db.sh
$SUDO chmod +x scripts/backup-db.sh 2>/dev/null || true
dire "sauvegarde de la base"
$SUDO $SAUVEGARDE || refuser "la sauvegarde a échoué, rien n'est déployé"

# 3. Poser les fichiers d'infra, en gardant les anciens pour les remettre si les réglages sont invalides.
AVANT="avant/$(date +%Y%m%d-%H%M%S)"
CADDY_CHANGE=non
cmp -s "$INFRA/deploy/ovh/Caddyfile" caddy/Caddyfile || CADDY_CHANGE=oui
for paire in $FICHIERS; do
  cible=${paire#*:}
  $SUDO mkdir -p "$AVANT/$(dirname "$cible")"
  [ ! -f "$cible" ] || $SUDO cp -p "$cible" "$AVANT/$cible"
  # cp écrit DANS le fichier existant : le conteneur Caddy continue de voir le même fichier.
  $SUDO cp "$INFRA/${paire%%:*}" "$cible"
done
$SUDO chmod +x deployer.sh scripts/backup-db.sh
remettre() {
  for paire in $FICHIERS; do
    cible=${paire#*:}
    [ ! -f "$AVANT/$cible" ] || $SUDO cp "$AVANT/$cible" "$cible"
  done
  noter_echec "infra $VERSION_INFRA"
  refuser "$* : les anciens fichiers sont remis, rien n'est déployé"
}
dc config -q || remettre "docker-compose invalide (variable manquante dans .env ?)"
dc run --rm --no-deps -T caddy caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile || remettre "Caddyfile invalide"

# Ne fait rien si rien n'a changé. La toute première fois, Caddy est recréé : quelques secondes de coupure.
AVANT_ID=$(dc ps -q caddy || true)
dc up -d --no-deps caddy
if [ "$CADDY_CHANGE" = oui ] && [ "$(dc ps -q caddy || true)" = "$AVANT_ID" ]; then
  dc exec -T caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile
fi
dc up -d --no-deps admin

# 4. Déployer, un service après l'autre. Au premier échec, on s'arrête.
for paire in $A_DEPLOYER; do
  s=${paire%:*}; version=${paire#*:}
  dossier="services/pokeledger-$s"
  garde="services.avant/pokeledger-$s"
  $SUDO rm -rf "$garde"
  $SUDO mv "$dossier" "$garde"
  $SUDO mkdir -p "$dossier"
  git -C "$TRAVAIL/$s" archive HEAD | $SUDO tar -x -C "$dossier"
  if ! $SUDO "$DEPLOYEUR" "$s" "$version" </dev/null; then
    $SUDO rm -rf "$dossier"
    $SUDO mv "$garde" "$dossier"
    noter_echec "$s $version"
    refuser "$s $version n'est pas en service, l'ancienne continue ; la suite est annulée"
  fi
done

$SUDO sed -i.x "s/^infra .*/infra $VERSION_INFRA/" DEPLOYED_VERSIONS
$SUDO rm -f DEPLOYED_VERSIONS.x
dire "terminé"
