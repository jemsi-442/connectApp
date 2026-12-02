#!/usr/bin/env bash
set -euo pipefail

write_archive() {
  docker compose run --rm -T --no-deps api sh -ec '
    if [ -n "${MEDIA_BUCKET:-}" ]; then
      echo "Use a bucket backup for S3 cover storage." >&2
      exit 1
    fi
    exec tar -C "${MEDIA_DIR:?}" -czf - .
  '
}

read_archive() {
  docker compose run --rm -T --no-deps -v "$1:/app/media" api sh -ec '
    cd /app/media
    if [ -n "$(find . -mindepth 1 -print -quit)" ]; then
      echo "The recovery volume must be empty." >&2
      exit 1
    fi
    exec tar -xzf - --no-same-owner --no-same-permissions
  '
}

source "$(dirname -- "$0")/volume-archive.sh"
volume_archive "$@"
