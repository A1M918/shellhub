#!/usr/bin/env bash
# install.sh — install shellhub into a bin directory.
#
#   ./install.sh             copy shellhub to ~/bin
#   ./install.sh --link      symlink ~/bin/shellhub -> repo script (dev mode)
#   ./install.sh --dry-run   preview actions, change nothing
#   ./install.sh --bin DIR   install into DIR instead of ~/bin
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/shellhub"
BIN_DIR="${SHELLHUB_BIN_DIR:-$HOME/bin}"
LOGDIR="${SHELLHUB_LOG_DIR:-$HOME/.local/state/shellhub}"
LOGFILE="$LOGDIR/install.log"
LINK=0
DRY=0

usage() {
  cat <<'EOF'
Usage: install.sh [--link] [--dry-run] [--bin DIR]

  (default)    copy shellhub to $BIN_DIR (~/bin unless overridden)
  --link       symlink $BIN_DIR/shellhub -> repo script
               (dev mode: edits in the repo apply instantly)
  --dry-run    preview actions, change nothing (logs are not written)
  --bin DIR    install directory (default: ~/bin)
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --link)    LINK=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --bin)     BIN_DIR="${2:?--bin needs a directory argument}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *)         echo "install.sh: unknown argument: $1" >&2; usage; exit 1 ;;
  esac
done

log() {
  printf '%s %s\n' "$(date '+%F %T')" "$*"
  if [ "$DRY" != 1 ]; then
    mkdir -p "$LOGDIR"
    printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOGFILE"
  fi
}

[ -f "$SRC" ] || { echo "install.sh: source script not found: $SRC" >&2; exit 1; }
command -v tmux >/dev/null 2>&1 || log "WARNING: tmux not found — shellhub requires tmux"

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) log "WARNING: $BIN_DIR is not on PATH" ;;
esac

DEST="$BIN_DIR/shellhub"

if [ -L "$DEST" ] || [ -e "$DEST" ]; then
  log "removing existing $DEST"
  [ "$DRY" = 1 ] || rm -f "$DEST"
fi

if [ "$LINK" = 1 ]; then
  log "linking $DEST -> $SRC"
  [ "$DRY" = 1 ] || ln -s "$SRC" "$DEST"
else
  log "copying $SRC -> $DEST"
  [ "$DRY" = 1 ] || cp "$SRC" "$DEST"
fi

log "chmod +x $DEST"
[ "$DRY" = 1 ] || chmod +x "$DEST"
log "done"