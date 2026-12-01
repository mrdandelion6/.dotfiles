# shared by run/override_dotfiles.sh , run/link_scripts.sh and bootstrap.sh: colors and ignore.txt matching.
# source it , then call load_ignore once and is_ignored <path relative to ~> per file

GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
RESET='\033[0m'

IGNORE_FILE="${IGNORE_FILE:-$HOME/.dotfiles/ignore.txt}"
IGNORE_PATTERNS=()
IGNORE_MATCH="" # the pattern is_ignored matched , for printing

# read ignore.txt into IGNORE_PATTERNS. a line can be a file or a folder (everything
# inside it is ignored) , with or without ~/ in front. blank lines and # comments are skipped
load_ignore() {
  IGNORE_PATTERNS=()
  [ -f "$IGNORE_FILE" ] || return 0
  local p
  while IFS= read -r p || [ -n "$p" ]; do
    p=${p%$'\r'} # windows line endings
    # trim spaces around the line
    p="${p#"${p%%[![:space:]]*}"}"
    p="${p%"${p##*[![:space:]]}"}"

    [[ -z "$p" || "$p" == \#* ]] && continue

    # ~/x , $HOME/x and x all mean the same file. a trailing / is optional for folders
    p=${p#\~/}
    p=${p#"$HOME"/}
    p=${p%/}
    [ -n "$p" ] && IGNORE_PATTERNS+=("$p")
  done < "$IGNORE_FILE"
}

# is_ignored <path relative to ~>: true if it's a pattern , or inside a pattern's folder
is_ignored() {
  local p
  for p in "${IGNORE_PATTERNS[@]}"; do
    if [[ "$1" == "$p" || "$1" == "$p"/* ]]; then
      IGNORE_MATCH=$p
      return 0
    fi
  done
  return 1
}
