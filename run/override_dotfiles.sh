#!/usr/bin/env bash

DOTFILES_DIR="$HOME/.dotfiles/dotfiles/home"

# colors and ignore.txt matching
source "$HOME/.dotfiles/dotfiles/lib/ignore.sh"
load_ignore

# find all files recursively in ~/.dotfiles/dotfiles/home
find "$DOTFILES_DIR" -type f | while IFS= read -r dotfile; do
  # get the relative path from ~/.dotfiles/dotfiles/home
  rel_path=${dotfile#"$DOTFILES_DIR"/}
  target="$HOME/$rel_path"

  # skip anything listed in ignore.txt
  if is_ignored "$rel_path"; then
    echo -e "${YELLOW}Ignoring:${RESET} $rel_path (matched pattern: $IGNORE_MATCH)"
    continue
  fi

  # skip if a symlink to this dotfile already exists
  # (-ef compares the files themselves , msys2 can spell one path two ways)
  if [[ -L "$target" && "$target" -ef "$dotfile" ]]; then
    echo -e "${BLUE}Exists:${RESET} ~/$rel_path"
    continue
  fi

  # create the target directory in home if it doesn't exist
  if ! mkdir -p "$(dirname "$target")"; then
    echo -e "${RED}Error:${RESET} could not create directory for ~/$rel_path" >&2
    continue
  fi

  # remove whatever is there (regular file or a symlink pointing elsewhere)
  if ! rm -f "$target"; then
    echo -e "${RED}Error:${RESET} could not remove ~/$rel_path" >&2
    continue
  fi

  # create symbolic link
  if ln -s "$dotfile" "$target"; then
    echo -e "${GREEN}Linked:${RESET} $dotfile -> ~/$rel_path"
  else
    echo -e "${RED}Error:${RESET} failed to link $dotfile -> ~/$rel_path" >&2
  fi
done
