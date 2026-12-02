#!/usr/bin/env bash
set -euo pipefail

write_archive() {
  docker compose exec -T auth sh -ec '
    case "$FIREBASE_PROJECT_ID" in demo-?*) ;; *) echo "Use a demo Firebase project." >&2; exit 1 ;; esac
    umask 077
    work=$(mktemp -d)
    trap '\''rm -rf -- "$work"'\'' EXIT
    firebase emulators:export "$work/snapshot" --project "$FIREBASE_PROJECT_ID" --only auth --non-interactive >&2
    printf "%s\n" "$FIREBASE_PROJECT_ID" > "$work/project-id"
    tar -C "$work" -czf - project-id snapshot/firebase-export-metadata.json snapshot/auth_export/accounts.json snapshot/auth_export/config.json
  '
}

read_archive() {
  docker compose run --rm -T --no-deps -v "$1:/home/node/state" auth sh -ec '
    cd /home/node/state
    if [ -n "$(find . -mindepth 1 -print -quit)" ]; then
      echo "The recovery volume must be empty." >&2
      exit 1
    fi
    umask 077
    tar -xzf - --no-same-owner --no-same-permissions --keep-old-files \
      project-id snapshot/firebase-export-metadata.json snapshot/auth_export/accounts.json snapshot/auth_export/config.json
    case "$FIREBASE_PROJECT_ID" in demo-?*) ;; *) echo "Use a demo Firebase project." >&2; exit 1 ;; esac
    if [ "$(cat project-id)" != "$FIREBASE_PROJECT_ID" ]; then
      echo "The archive belongs to another Firebase project." >&2
      exit 1
    fi
  '
}

source "$(dirname -- "$0")/volume-archive.sh"
volume_archive "$@"
