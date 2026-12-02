# Shared by the cover and Auth Emulator commands. The caller supplies write_archive
# (archive on stdout) and read_archive (fresh volume as $1, archive on stdin).
volume_archive() (
  umask 077
  if [[ $# != 2 ]]; then
    echo "Usage: $0 dump|restore ARCHIVE" >&2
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
      write_archive > "$partial"
      gzip -t -- "$partial"
      ln -- "$partial" "$archive"
      ;;
    restore)
      if [[ ! -f $archive || ! -r $archive ]]; then
        echo 'Choose a readable archive file.' >&2
        exit 1
      fi
      gzip -t -- "$archive"
      volume=$(docker volume create)
      trap 'docker volume rm "$volume" >/dev/null' EXIT
      read_archive "$volume" < "$archive"
      trap - EXIT
      printf '%s\n' "$volume"
      ;;
    *)
      echo 'Choose dump or restore.' >&2
      exit 2
      ;;
  esac
)
