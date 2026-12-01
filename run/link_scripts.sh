#!/usr/bin/env bash
# link_scripts.sh: link each script in dotfiles/scripts into ~/.local/bin
# usage: run/link_scripts.sh [-f | --force]
#   when a link would replace something else , it asks first: y , n , or a (yes to all)
#   -f , --force  replace without asking
set -euo pipefail

FORCE=0
for arg in "$@"; do
  case "$arg" in
    -f|--force) FORCE=1 ;;
    -h|--help)
      sed -n '2,5s/^# \{0,1\}//p' "$0"
      exit 0
      ;;
    *)
      echo "unknown option: $arg (see --help)" >&2
      exit 1
      ;;
  esac
done
REPLACE_ALL=0 # set when you answer a (yes to all)

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../dotfiles" && pwd)"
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

  if [[ "$FORCE" -eq 1 || "$REPLACE_ALL" -eq 1 ]]; then
    return 0
  fi

  if [[ ! -t 0 ]]; then
    echo -e "${YELLOW}Note:${RESET} no terminal to ask in , use --force to replace without asking"
    return 1 # no terminal to ask in , so skip
  fi

  while true; do
    read -r -p "$(echo -e "${YELLOW}Target exists:${RESET} $target. Replace it? [y/N/a] (a = yes to all) ")" answer
    case "$answer" in
      [yY]|[yY][eE][sS])
        return 0
        ;;
      ""|[nN]|[nN][oO])
        return 1
        ;;
      [aA]|[aA][lL][lL])
        REPLACE_ALL=1
        return 0
        ;;
      *)
        echo "Please answer y (replace) , n (skip) or a (replace this and all the rest)."
        ;;
    esac
  done
}

# link one name in BIN_DIR to a script
link_one() {
  local script=$1 link_name=$2
  local target="$BIN_DIR/$link_name"
  local rel_target=${target#"$HOME"/}

  # skip anything listed in ignore.txt
  if is_ignored "$rel_target"; then
    echo -e "${YELLOW}Ignoring:${RESET} $rel_target (matched pattern: $IGNORE_MATCH)"
    return 0
  fi

  # skip if a symlink to this script already exists
  # (-ef compares the files themselves , msys2 can spell one path two ways)
  if [[ -L "$target" && "$target" -ef "$script" ]]; then
    echo -e "${BLUE}Exists:${RESET} ~/$rel_target"
    return 0
  fi

  if [[ -L "$target" && ! -e "$target" ]]; then
    # broken link (ex. the script it pointed at was removed) , nothing to lose
    rm -f -- "$target"
  elif [[ -e "$target" || -L "$target" ]]; then
    if [[ -d "$target" && ! -L "$target" ]]; then
      echo -e "${RED}Error:${RESET} ~/$rel_target is a directory , skipping" >&2
      return 0
    fi

    if ! confirm_override "$target"; then
      echo -e "${YELLOW}Skipped:${RESET} ~/$rel_target"
      return 0
    fi

    if ! rm -f -- "$target"; then
      echo -e "${RED}Error:${RESET} could not remove ~/$rel_target" >&2
      return 0
    fi
  fi

  if ln -s -- "$script" "$target"; then
    echo -e "${GREEN}Linked:${RESET} $script -> ~/$rel_target"
  else
    echo -e "${RED}Error:${RESET} failed to link $script -> ~/$rel_target" >&2
  fi
}

found=0

# the list comes in on fd 3 so stdin stays the terminal for the replace prompt
while IFS= read -r -d '' -u 3 script; do
  found=1

  script_name="$(basename -- "$script")"
  link_name="${script_name%.sh}"

  if [[ -z "$link_name" ]]; then
    echo -e "${RED}Error:${RESET} script with empty link name: $script" >&2
    continue
  fi

  if [[ ! -x "$script" ]]; then
    echo -e "${YELLOW}Warning:${RESET} source is not executable: $script"
  fi

  # a script can go by more names with a "# links: a b c" line ,
  # it then checks basename "$0" to know which one was run (see scripts/nt)
  extra=$(sed -n 's/^# links:[[:space:]]*//p' "$script" | tr -d '')

  for name in $link_name $extra; do
    link_one "$script" "$name"
  done
done 3< <(find "$SCRIPTS_DIR" -type f -print0 | sort -z)

if [[ "$found" -eq 0 ]]; then
  echo -e "${YELLOW}Warning:${RESET} no scripts found in: $SCRIPTS_DIR"
fi
