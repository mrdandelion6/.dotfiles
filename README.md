# dotfiles

my dotfiles for linux (arch). does not include [my neovim config](https://github.com/mrdandelion6/six.nvim).

## desc

this repository is a version control over my dotfiles like `.bashrc`. you can also find scripts i use in `scripts/` that get linked to `.local/bin` when you run `./link_scripts.sh`.

you can back up and remove any dotfiles in `~` that are also in this repo. then you can create symbolic links in `~` that point to the dotfiles in this repo. this is done using the `backup_dotfiles.sh` and `override_dotfiles.sh` scripts (see **setup** below).

## how the shell config is split

my login shell is bash , but interactive sessions run fish. `.bashrc` sets up the environment , then hands over to fish. so the config is split by what each piece needs:

| what                                                                      | where                                                  | why                                                                           |
| ------------------------------------------------------------------------- | ------------------------------------------------------ | ----------------------------------------------------------------------------- |
| environment (`PATH` , `envdir` , uv , `EDITOR` , ...)                     | `.bashrc` part 1 , all exported                        | fish inherits exported variables from bash , so this is written once          |
| commands (`mkvenv` , `welcome` , `tn` , ...)                              | `scripts/` , linked into `~/.local/bin`                | a script runs in its own bash process , so fish and bash can both call it     |
| helpers for the scripts                                                   | `lib/common.sh`                                        | sourced by scripts , not linked                                               |
| aliases                                                                   | `.config/shell/aliases`                                | both shells source it. only use the plain `alias name='command'` form         |
| vi key layout                                                             | `.config/shell/vi-keys`                                | one colemak / qwerty table , each shell binds what it can                     |
| prompt                                                                    | `.config/starship.toml` , `.config/starship-path.toml` | starship works in both shells                                                 |
| things that change the shell itself (`actvenv` , vi mode , `src` , hooks) | `.bashrc` part 2 and `.config/fish/config.fish`        | these have to run inside the shell , so each shell gets its own short version |

startup goes like this:

```
terminal -> bash -> .bashrc part 1 (env) -> guard -> exec fish -> config.fish
                                                 \-> NOFISH set , no fish , or started from fish -> .bashrc part 2
```

to stay in bash for one session , run `NOFISH=1 bash`. typing `bash` from inside fish also stays in bash.

### adding something new

- if it just _does_ something (prints , creates files , runs programs) , make it a script in `scripts/` with `#!/usr/bin/env bash` at the top , then run `./link_scripts.sh`. both shells get it.
- one script can answer to several names: add a `# links: a b c` line and `link_scripts.sh` links each name to it. the script checks `basename "$0"` to see which name ran (see `scripts/nt` , which is `nt` , `ntcc` , `tntcr` , ...).
- if it has to _change the shell_ (`cd` , activating a venv , setting a variable in the current shell , key binds) , it has to be a function in both `.bashrc` part 2 and `config.fish`. keep these small and put the real logic in a script (see how `actvenv` uses `venvpath`).
- if it's a short alias , put it in `.config/shell/aliases`.
- if it's an environment variable , `export` it in `.bashrc` part 1.

## setup

clone this repo in home

```bash
cd ~
git clone git@github.com:mrdandelion6/.dotfiles.git
```

**optional**: backup current dot files into `~/backup_dotfiles/`

```bash
chmod u+x ~/.dotfiles/backup_dotfiles.sh
~/.dotfiles/backup_dotfiles.sh
```

override current dot files with symbolic links

```bash
chmod u+x ~/.dotfiles/override_dotfiles.sh
~/.dotfiles/override_dotfiles.sh
```

link the scripts into `~/.local/bin`

```bash
~/.dotfiles/link_scripts.sh
```

**optional**: if you want to restore everything from `~/backup_dotfiles/` (this replaces the links with the backed up files)

```bash
cp -r ~/backup_dotfiles/. ~/
```

and if you want to ignore something from being overriden , create a file `ignore.txt` in the root of this repo and add paths to ignore , one per line. a path can be a file or a folder (everything inside it gets skipped) , with or without `~/` in front. for example:

```bash
~/.config/wezterm
.config/fastfetch/config.jsonc
```

`link_scripts.sh` reads the same file , matched by where the link goes (ex. `.local/bin/nvim` skips the nvim wrapper).

`ignore.txt` is gitignored , so each machine can have its own.

## .bashrc deps

no deps are strictly required to use this `.bashrc` , unless you want to invoke custom commands.

```bash
# useful
pacman -S gvim inetutils pv # vim-gtk3 instead of gvim for apt

# cool
yay -S fastfetch

# for python mkvenv utilities
pacman -S uv

# interactive shell (.bashrc hands over to fish) and the prompt both shells share
pacman -S fish starship

# for zoxide (the e command)
pacman -S zoxide

# for remote mounting
pacman -S sshfs fusermount

# for wezterm
pacman -S ttf-3270-nerd

# if using arch wayland
pacman -S yay wl-clipboard

# if using ubuntu instead
sudo apt install xclip
```

without fish , `.bashrc` just stays in bash. without starship , the prompt falls back to a plain `$ `.

## vim layout

`setc` switches to colemak-dh and `setq` back to qwerty. the choice is saved in `~/.config/editor/layout` , and everything reads that one file: the vi motions in bash and fish , and `.vimrc`. it doesn't depend on neovim.

the key remaps themselves are in `.config/shell/vi-keys`. each row is `layout key readline-function fish-function` , and a `-` means that shell has no equivalent so the key is left alone.

## local variables

if you want to have local variables to store differing file paths across devices , then create and edit the file `~/.bash_vars`. everything in it gets exported , so fish and the scripts see it too.

`envdir` , `uv_python_dir` and `uv_cache_dir` default to `~/.envs` and uv's own folders , but only if nothing set them already.

here is a sample:

```bash
fall_courses="/mnt/hdd2/study/bsc/y4/fall_courses"
fall_taships="/mnt/hdd2/study/bsc/other/ta-ship/2025-2026/fall_taships"
envdir="/mnt/hdd1/.envs/arch"
uv_python_dir="/mnt/hdd1/.envs/arch/.python"
uv_cache_dir="/mnt/hdd1/.envs/arch/.cache/uv"
```

for other machine specific setup , use `~/.bash_local`. it's sourced at the end of part 1 , so only exported variables carry over to fish. for example:

```bash
export PATH="$HOME/some/tool/bin:$PATH"
```

## more tools i use

to see a list of some tools i use for terminal and dev , see [tools.md](tools.md)

## windows

these also work on windows through msys2 , see [my winfiles](https://github.com/mrdandelion6/.winfiles) for how.
