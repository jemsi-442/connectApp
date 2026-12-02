#!/usr/bin/env bash
set -euo pipefail
umask 077

usage() {
  echo 'Usage: dev/db-backup.sh dump ARCHIVE | restore ARCHIVE NEW_DATABASE' >&2
  exit 2
}

case "${1:-}" in
  dump)
    [[ $# == 2 ]] || usage
    archive=$2
    if [[ -e $archive || -L $archive ]]; then
      echo 'Choose a new archive path.' >&2
      exit 1
    fi
    # Publish only a complete dump. A concurrent backup cannot replace the same file.
    partial=$(mktemp -- "${archive}.partial.XXXXXXXX")
    trap 'rm -f -- "$partial"' EXIT
    docker compose exec -T db sh -ec '
      exec pg_dump --username="$POSTGRES_USER" --dbname="$POSTGRES_DB" --format=custom
    ' > "$partial"
    ln -- "$partial" "$archive"
    ;;
  restore)
    [[ $# == 3 ]] || usage
    archive=$2
    target=$3
    if [[ ! -f $archive || ! -r $archive ]]; then
      echo 'Choose a readable archive file.' >&2
      exit 1
    fi
    # pg_restore also accepts connection strings. Accept a single database name here.
    if [[ ! $target =~ ^[a-z_][a-z0-9_]{0,62}$ ]]; then
      echo 'Use a lowercase database name of up to 63 letters, digits or underscores.' >&2
      exit 2
    fi
    docker compose exec -T db sh -ec '
      target=$1
      createdb --username="$POSTGRES_USER" --template=template0 -- "$target"
      exec pg_restore --username="$POSTGRES_USER" --dbname="$target" \
        --single-transaction --exit-on-error --no-owner --no-privileges
    ' sh "$target" < "$archive"
    ;;
  *) usage ;;
esac
