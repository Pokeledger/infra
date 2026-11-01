#!/usr/bin/env bash
# Supprime les clones de ./services/ devenus inutiles (les images Docker sont déjà construites).
# SÉCURITÉ : un clone avec modifications non commitées ou commits non poussés est CONSERVÉ.
set -uo pipefail
cd "$(dirname "$0")/.."
[[ -d services ]] || exit 0

for dir in services/*/; do
  [[ -d "$dir" ]] || continue
  name=$(basename "$dir")
  if [[ ! -d "$dir/.git" ]]; then
    echo "⚠ $name : pas un clone git, conservé"; continue
  fi
  if [[ -n "$(git -C "$dir" status --porcelain)" ]]; then
    echo "⚠ $name : modifications non commitées, conservé"; continue
  fi
  if [[ -n "$(git -C "$dir" log --branches --not --remotes --oneline 2>/dev/null)" ]]; then
    echo "⚠ $name : commits non poussés, conservé"; continue
  fi
  rm -rf "$dir"
  echo "✓ $name supprimé (image déjà construite)"
done
rmdir services 2>/dev/null || true
exit 0
