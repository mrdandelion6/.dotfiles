# packages

the packages these dotfiles use. none of it is strictly required , the shell configs check for each tool and skip what isn't installed. without fish , `.bashrc` just stays in bash. without starship , the prompt falls back to a plain `$ `.

## bootstrap

`./bootstrap.sh` installs the **day to day** section below in one go. it doesn't install anything from **tools for specific scripts** , get those yourself only if you need them.

- it detects the distro and asks you to confirm your system is up to date first (`sudo pacman -Syu` on arch , `sudo apt update && sudo apt upgrade` on ubuntu/debian).
- on arch it installs with `yay` , and builds `yay` from the aur first if it's missing.
- on ubuntu/debian it uses the `apt` versions of the same packages. anything your release doesn't have (ex. `eza` , `starship` , `fastfetch` on older ubuntu) is skipped and listed at the end , along with where to get it. `fdfind` and `batcat` get linked to `fd` and `bat` in `~/.local/bin`.

run it as your normal user , it calls `sudo` itself.

the lists below are for arch. if you change the day to day list , change the lists at the top of `bootstrap.sh` too.

## day to day

the tools i actually use myself:

```bash
# shell
yay -S fish tmux

# edit
yay -S gvim neovim

# finding
yay -S fd ripgrep fzf zoxide

# viewing
yay -S bat jq eza starship

# visual
yay -S fastfetch ttf-3270-nerd

# clipboard for the vi bindings in bash and vim (wayland)
yay -S wl-clipboard
```

## tools for specific scripts

some scripts in `dotfiles/scripts/` are small helpers on top of a tool , not things that need the tool to work. the venv scripts are shortcuts for `uv` , the `p4_` scripts are shortcuts for perforce. if you don't use the tool , you don't need the scripts either , so `bootstrap.sh` doesn't install these. get one only if you want the scripts that go with it. without it , those scripts just fail with "command not found".

```bash
# mkvenv , upvenv , rmvenv and the other venv scripts are built on uv
yay -S uv

# tar_all_dirs shows each archive's progress with pv
yay -S pv

# ssh_mount and ssh_unmount mount remote folders with sshfs (ssh_unmount calls fusermount , which is in fuse2)
yay -S sshfs fuse2

# p4_pull_head and p4_shelf_diff are built on the perforce cli
yay -S p4
```

## machine specific

not installed by `bootstrap.sh` , only for machines that need them:

```bash
# cuda support for my 1080ti
pacman -S cuda-12.9.1 gcc14
```
