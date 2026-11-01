#!/usr/bin/env bash
# Clone ou met à jour chaque repo listé dans repos.txt, dans ./services/
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p services
while read -r name url branch; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  if [[ -d "services/$name/.git" ]]; then
    echo "→ update $name ($branch)"
    git -C "services/$name" fetch -q origin
    git -C "services/$name" checkout -q "$branch"
    git -C "services/$name" pull -q --ff-only origin "$branch"
  else
    echo "→ clone $name ($branch)"
    git clone -q -b "$branch" "$url" "services/$name"
  fi
done < repos.txt
