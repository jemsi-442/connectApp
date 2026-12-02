#!/usr/bin/env bash
set -euo pipefail
umask 077

if [[ $# != 2 ]]; then
  echo 'Usage: dev/cover-backup.sh dump|restore ARCHIVE' >&2
  exit 2
fi
archive=$2

case "$1" in
  dump)
    if [[ -e $archive || -L $archive ]]; then
      echo 'Choose a new archive path.' >&2
      exit 1
    fi
    partial=$(mktemp -- "${archive}.partial.XXXXXXXX")
    trap 'rm -f -- "$partial"' EXIT
    docker compose run --rm -T --no-deps api sh -ec '
      if [ -n "${MEDIA_BUCKET:-}" ]; then
        echo "Use a bucket backup for S3 cover storage." >&2
        exit 1
      fi
      exec tar -C "${MEDIA_DIR:?}" -czf - .
    ' > "$partial"
    gzip -t -- "$partial"
    ln -- "$partial" "$archive"
    ;;
  restore)
    if [[ ! -f $archive || ! -r $archive ]]; then
      echo 'Choose a readable cover archive.' >&2
      exit 1
    fi
    gzip -t -- "$archive"
    # Docker allocates a fresh volume on each restore, including concurrent attempts.
    volume=$(docker volume create)
    trap 'docker volume rm "$volume" >/dev/null' EXIT
    docker compose run --rm -T --no-deps -v "$volume:/app/media" api sh -ec '
      cd /app/media
      if [ -n "$(find . -mindepth 1 -print -quit)" ]; then
        echo "The recovery volume must be empty." >&2
        exit 1
      fi
      exec tar -xzf - --no-same-owner --no-same-permissions
    ' < "$archive"
    trap - EXIT
    printf '%s\n' "$volume"
    ;;
  *)
    echo 'Choose dump or restore.' >&2
    exit 2
    ;;
esac
