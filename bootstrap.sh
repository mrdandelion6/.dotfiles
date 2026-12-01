#!/usr/bin/env bash
# bootstrap.sh: install the day to day tools from docs/packages.md
# supports: arch (yay , builds yay from the aur if it's missing) and ubuntu/debian (apt)
# run it as your normal user , it calls sudo itself
#
# usage: ./bootstrap.sh

set -euo pipefail

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$DOTFILES_DIR/dotfiles/lib/ignore.sh" # just for the colors

info() { echo -e "${BLUE}::${RESET} $*"; }
success() { echo -e "${GREEN}::${RESET} $*"; }
warn() { echo -e "${YELLOW}warning:${RESET} $*"; }
error() { echo -e "${RED}error:${RESET} $*" >&2; }

NOTES=()
note() { NOTES+=("$*"); }

# ============================================================
#  PACKAGES
# ============================================================
# keep these in sync with the day to day list in docs/packages.md. the tools for
# specific scripts (uv , pv , sshfs , p4) are left out on purpose , see docs/packages.md
ARCH_DAILY=(
  fish tmux                                   # shell
  gvim neovim                                 # edit
  fd ripgrep fzf zoxide                       # finding
  bat jq eza starship                         # viewing
  fastfetch ttf-3270-nerd                     # visual
  wl-clipboard                                # clipboard for the vi bindings in bash and vim
)
APT_DAILY=(
  fish tmux
  vim-gtk3 neovim
  fd-find ripgrep fzf zoxide
  bat jq eza starship
  fastfetch
  wl-clipboard
)

# ============================================================
#  HELPERS
# ============================================================
ask_yes_no() {
  local answer
  read -r -p "$(echo -e "${YELLOW}?${RESET} $1 [y/N] ")" answer
  [[ "$answer" =~ ^[Yy] ]]
}

detect_distro() {
  if command -v pacman &>/dev/null; then
    DISTRO=arch
    success "arch detected , proceeding with install"
  elif command -v apt-get &>/dev/null; then
    DISTRO=apt
    success "ubuntu/debian detected , proceeding with install"
  else
    error "no pacman or apt found. only arch and ubuntu/debian are supported"
    exit 1
  fi
}

check_up_to_date() {
  echo ""
  if [ "$DISTRO" = arch ]; then
    info "make sure your system is up to date first. if it isn't , run: sudo pacman -Syu"
  else
    info "make sure your system is up to date first. if it isn't , run: sudo apt update && sudo apt upgrade"
  fi
  if ! ask_yes_no "continue with the install?"; then
    echo "stopped , nothing was installed"
    exit 0
  fi
  echo ""
}

# ============================================================
#  ARCH
# ============================================================
install_yay() {
  if command -v yay &>/dev/null; then
    success "yay already installed"
    return
  fi
  info "yay not found , building it from the aur..."
  sudo pacman -S --needed --noconfirm git base-devel
  local tmp
  tmp=$(mktemp -d)
  git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
  (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp"
  success "yay installed"
}

install_arch() {
  install_yay
  info "installing packages..."
  yay -S --needed "${ARCH_DAILY[@]}"
}

# ============================================================
#  UBUNTU / DEBIAN
# ============================================================
# older releases don't have every package (eza , starship , fastfetch are newer).
# install what apt has and list the rest at the end
apt_install() {
  local pkg have=() missing=()
  for pkg in "$@"; do
    if apt-cache show "$pkg" &>/dev/null; then
      have+=("$pkg")
    else
      missing+=("$pkg")
    fi
  done
  if [ ${#have[@]} -gt 0 ]; then
    sudo apt-get install -y "${have[@]}"
  fi
  for pkg in "${missing[@]}"; do
    warn "$pkg isn't in your apt repos , skipping"
    note "$pkg isn't in your apt repos. install it another way (its github releases , or its own install script)"
  done
}

# debian names some commands differently , link the usual names into ~/.local/bin
link_debian_name() {
  local want="$1" have="$2"
  if ! command -v "$want" &>/dev/null && command -v "$have" &>/dev/null; then
    mkdir -p "$HOME/.local/bin"
    ln -sf "$(command -v "$have")" "$HOME/.local/bin/$want"
    success "linked $have to ~/.local/bin/$want"
  fi
}

install_apt() {
  info "updating package lists..."
  sudo apt-get update
  info "installing packages..."
  apt_install "${APT_DAILY[@]}"

  link_debian_name fd fdfind
  link_debian_name bat batcat

  note "ttf-3270-nerd isn't in apt. get 3270 from https://www.nerdfonts.com/font-downloads and put it in ~/.local/share/fonts"
}

# ============================================================
#  MAIN
# ============================================================
main() {
  if [ "$EUID" -eq 0 ]; then
    error "run this as your normal user , not root. it uses sudo when it needs to"
    exit 1
  fi

  echo ""
  echo -e "${BLUE}========================================${RESET}"
  echo -e "${BLUE}        dotfiles bootstrap script       ${RESET}"
  echo -e "${BLUE}========================================${RESET}"
  echo ""

  detect_distro
  check_up_to_date

  case $DISTRO in
    arch) install_arch ;;
    apt) install_apt ;;
  esac

  if [ ${#NOTES[@]} -gt 0 ]; then
    echo ""
    echo -e "${YELLOW}notes:${RESET}"
    local n
    for n in "${NOTES[@]}"; do
      echo "  - $n"
    done
  fi

  echo ""
  echo -e "${GREEN}========================================${RESET}"
  echo -e "${GREEN}   done!                                ${RESET}"
  echo -e "${GREEN}========================================${RESET}"
  echo ""
  echo "next steps: run run/override_dotfiles.sh and run/link_scripts.sh if you haven't (see README.md)"
  echo ""
}

main "$@"
