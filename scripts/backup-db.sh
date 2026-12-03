#!/usr/bin/env bash
# Sauvegarde de la base PokeLedger : un fichier pg_dump (format "custom", déjà compressé) par exécution,
# puis suppression des sauvegardes plus vieilles que BACKUP_KEEP_DAYS jours.
#
# Usage (depuis le dossier du repo d'infra, là où se trouve docker-compose.yml) :
#   ./scripts/backup-db.sh                       # écrit dans ./backups, garde 7 jours
#   BACKUP_DIR=/var/backups/pokeledger BACKUP_KEEP_DAYS=14 ./scripts/backup-db.sh
#
# Aucun mot de passe ici : pg_dump tourne DANS le conteneur postgres, avec ses propres variables.
# Les sauvegardes contiennent toutes les données (dont les empreintes de mots de passe) :
# dossier et fichiers lisibles par le propriétaire seulement, jamais dans git.
set -euo pipefail

cd "$(dirname "$0")/.."

BACKUP_DIR="${BACKUP_DIR:-./backups}"
BACKUP_KEEP_DAYS="${BACKUP_KEEP_DAYS:-7}"

case "$BACKUP_KEEP_DAYS" in
  ''|*[!0-9]*) echo "BACKUP_KEEP_DAYS doit être un nombre entier de jours." >&2; exit 2 ;;
esac
if [ "$BACKUP_KEEP_DAYS" -lt 1 ]; then
  echo "BACKUP_KEEP_DAYS doit valoir au moins 1 jour." >&2
  exit 2
fi

umask 077
mkdir -p "$BACKUP_DIR"

stamp="$(date +%Y%m%d-%H%M%S)"
final="$BACKUP_DIR/pokeledger-$stamp.dump"
partial="$final.partial"

# Un fichier partiel n'est jamais pris pour une sauvegarde : il est effacé si quelque chose échoue.
trap 'rm -f "$partial"' EXIT

docker compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom' > "$partial"

if [ ! -s "$partial" ]; then
  echo "Sauvegarde vide : abandon (rien n'est supprimé)." >&2
  exit 1
fi

mv "$partial" "$final"
trap - EXIT
echo "Sauvegarde écrite : $final ($(wc -c < "$final") octets)"

# Nettoyage seulement APRÈS une sauvegarde réussie. En minutes : « -mtime +N » laisserait un jour de trop.
find "$BACKUP_DIR" -maxdepth 1 -name 'pokeledger-*.dump' -type f -mmin +"$((10#$BACKUP_KEEP_DAYS * 1440))" -print -delete \
  | sed 's/^/Ancienne sauvegarde supprimée : /'
