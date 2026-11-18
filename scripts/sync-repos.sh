#!/usr/bin/env bash
# Clone ou met à jour chaque repo listé dans repos.txt, dans ./services/.
# Un repo absent, inaccessible ou vide est ignoré avec un avertissement
# (il ne bloque pas `./start-all.sh`). Un clone avec modifications locales n'est pas touché.
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p services

git() {
  command git \
    -c url.git@ssh.bitbucket.org:.insteadOf=git@bitbucket.org: \
    -c url.ssh://git@ssh.bitbucket.org/.insteadOf=ssh://git@bitbucket.org/ \
    "$@"
}

while read -r name url branch; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  if [[ "${NO_FRONT:-0}" == "1" && "$name" == "pokeledger-frontend" ]]; then
    echo "– $name ignoré (--no-front)"; continue
  fi
  dir="services/$name"

  if [[ -d "$dir/.git" ]]; then
    echo "→ update $name ($branch)"
    if ! git -C "$dir" fetch -q origin 2>/dev/null; then
      echo "⚠ $name : fetch impossible, copie locale conservée"; continue
    fi
    if [[ -n "$(git -C "$dir" status --porcelain)" ]]; then
      echo "⚠ $name : modifications locales, pas de mise à jour"; continue
    fi
    git -C "$dir" checkout -q "$branch" 2>/dev/null \
      && git -C "$dir" pull -q --ff-only origin "$branch" \
      || echo "⚠ $name : mise à jour impossible (branche '$branch' ?)"
  else
    if ! heads=$(git ls-remote --heads "$url" "$branch" 2>/dev/null); then
      echo "⚠ $name : introuvable ou inaccessible ($url) — ignoré"; continue
    fi
    if [[ -z "$heads" ]]; then
      echo "⚠ $name : branche '$branch' absente (repo vide ?) — ignoré"; continue
    fi
    echo "→ clone $name ($branch)"
    git clone -q -b "$branch" "$url" "$dir" || echo "⚠ $name : clone échoué"
  fi
done < repos.txt
exit 0
