#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="${SCRIPTS_DIR:-$DOTFILES_DIR/scripts}"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"

# colors and ignore.txt matching. scripts are matched by where their link goes ,
# relative to ~ (ex. .local/bin/nvim , or .local/bin to skip all of them)
source "$DOTFILES_DIR/lib/ignore.sh"
load_ignore

if [[ ! -d "$SCRIPTS_DIR" ]]; then
  echo -e "${RED}Error:${RESET} scripts directory not found: $SCRIPTS_DIR" >&2
  exit 1
fi

mkdir -p "$BIN_DIR"

confirm_override() {
  local target=$1
  local answer

  if [[ ! -t 0 ]]; then
    return 1 # no terminal to ask in , so skip
  fi

  while true; do
    read -r -p "$(echo -e "${YELLOW}Target exists:${RESET} $target. Override or skip? [o/S] ")" answer
    case "$answer" in
      [oO]|[oO][vV][eE][rR][rR][iI][dD][eE])
        return 0
        ;;
      ""|[sS]|[sS][kK][iI][pP])
        return 1
        ;;
      *)
        echo "Please answer 'o' to override or 's' to skip."
        ;;
    esac
  done
}

found=0

while IFS= read -r -d '' script; do
  found=1

  script_name="$(basename -- "$script")"
  link_name="${script_name%.sh}"

  if [[ -z "$link_name" ]]; then
    echo -e "${RED}Error:${RESET} script with empty link name: $script" >&2
    continue
  fi

  target="$BIN_DIR/$link_name"
  rel_target=${target#"$HOME"/}

  # skip anything listed in ignore.txt
  if is_ignored "$rel_target"; then
    echo -e "${YELLOW}Ignoring:${RESET} $rel_target (matched pattern: $IGNORE_MATCH)"
    continue
  fi

  # skip if a symlink to this script already exists
  # (-ef compares the files themselves , msys2 can spell one path two ways)
  if [[ -L "$target" && "$target" -ef "$script" ]]; then
    echo -e "${BLUE}Exists:${RESET} ~/$rel_target"
    continue
  fi

  if [[ -e "$target" || -L "$target" ]]; then
    if [[ -d "$target" && ! -L "$target" ]]; then
      echo -e "${RED}Error:${RESET} ~/$rel_target is a directory , skipping" >&2
      continue
    fi

    if ! confirm_override "$target"; then
      echo -e "${YELLOW}Skipped:${RESET} ~/$rel_target"
      continue
    fi

    if ! rm -f -- "$target"; then
      echo -e "${RED}Error:${RESET} could not remove ~/$rel_target" >&2
      continue
    fi
  fi

  if ln -s -- "$script" "$target"; then
    echo -e "${GREEN}Linked:${RESET} $script -> ~/$rel_target"
  else
    echo -e "${RED}Error:${RESET} failed to link $script -> ~/$rel_target" >&2
    continue
  fi

  if [[ ! -x "$script" ]]; then
    echo -e "${YELLOW}Warning:${RESET} source is not executable: $script"
  fi
done < <(find "$SCRIPTS_DIR" -type f -print0 | sort -z)

if [[ "$found" -eq 0 ]]; then
  echo -e "${YELLOW}Warning:${RESET} no scripts found in: $SCRIPTS_DIR"
fi
