# fish config.
#
# bash runs first (it's the login shell) and hands interactive sessions to fish at the
# end of part 1 of ~/.bashrc, so every exported variable (PATH, envdir, uv, LS_COLORS,
# LAYOUT_FILE, ...) is already set when this runs. only things that change this shell
# itself live here; everything else is a command in ~/.local/bin shared with bash.

status is-interactive; or exit

# welcome prints instead of fish's default greeting
set -g fish_greeting

# //================ aliases =================//
# //==========================================//
# aliases shared with bash
test -f ~/.config/shell/aliases; and source ~/.config/shell/aliases
test "$is_msys" = true; and test -f ~/.config/shell/aliases-msys; and source ~/.config/shell/aliases-msys

alias src='source ~/.config/fish/config.fish'

function alert --description 'notify when the previous command finishes (use: cmd; alert)'
    set -l last_status $status
    set -l icon terminal
    test $last_status -eq 0; or set icon error
    notify-send --urgency=low -i $icon (string replace -r '\s*[;&|]\s*alert$' '' -- $history[1])
end
# //==========================================//
# //==========================================//
#
# //================= prompt =================//
# //==========================================//
# inside a neovim :terminal, conf.d/nvim.fish tells neovim the directory and sets up the
# claude wrapper. it lives in my nvim config (six.nvim, shell/nvim.fish), which links it
# into conf.d, and fish sources conf.d by itself

# no [N]/[I] vi mode indicator in front of the prompt, to match bash
function fish_mode_prompt
end

# no window title in nvim's terminal on msys2. windows 10's old console layer (which nvim
# uses there) prints the \ that ends the title code as text. the prompt markers and
# terminal queries that do the same are turned off where .bashrc starts fish
if set -q NVIM; and test "$is_msys" = true
    function fish_title
    end
end

# on msys2 starship is a windows program and writes its own path into the init as
# 'D:\...\starship.exe' , which fish can't run , so swap that for plain starship
if type -q starship
    starship init fish --print-full-init | string replace -a -r "'[A-Za-z]:[^']*starship\.exe'" starship | source
end

# zoxide, as e
type -q zoxide; and zoxide init fish --cmd e | source
# //==========================================//
# //==========================================//
#
# //================== vim ===================//
# //==========================================//
function set_vim --description 'apply the vi key layout and clipboard bindings'
    # vi normal , visual and operator mode remaps from the shared $VI_KEYS_FILE, for the layout in $LAYOUT_FILE.
    # these are user bindings on top of fish's vi presets, so erasing one brings the
    # preset back
    if test -f "$VI_KEYS_FILE"
        set -l rows
        for line in (string match -rv '^\s*(#|$)' < $VI_KEYS_FILE)
            set -a rows (string replace -ar '\s+' ' ' -- (string trim -- $line))
        end

        # clear the remaps from before, so switching layouts doesn't leave stale keys
        for row in $rows
            set -l f (string split ' ' -- $row)
            bind -M default -e $f[2] 2>/dev/null
            bind -M visual -e $f[2] 2>/dev/null
            bind -M operator -e $f[2] 2>/dev/null
        end

        set -l layout
        test -f "$LAYOUT_FILE"; and set layout (string trim -- (cat $LAYOUT_FILE))

        for row in $rows
            set -l f (string split ' ' -- $row)
            test "$f[1]" = "$layout"; or continue
            switch $f[4]
                case -
                    # no fish equivalent in normal mode
                case 'mode:*'
                    bind -M default -m (string replace 'mode:' '' -- $f[4]) $f[2] repaint-mode
                case '*'
                    bind -M default $f[2] (string split ',' -- $f[4])
            end
            # visual mode column
            if set -q f[5]; and test "$f[5]" != -
                bind -M visual $f[2] (string split ',' -- $f[5])
            end
            # operator mode column (the motion after d , c or y)
            if set -q f[6]; and test "$f[6]" != -
                bind -M operator $f[2] "fish_vi_exec_motion $f[6]"
            end
        end

        # text objects after d , c and y (diw , ci\" , yib , ...). fish's presets use i for
        # inner. on colemak i is a movement key (di deletes right) , so the presets are
        # taken out and copied to l instead , like in nvim. on qwerty the presets come back.
        # these are whole sequences in normal mode , not operator mode motions.
        # the presets are saved once , since they're erased while on colemak
        set -q __vi_inner_objects
        or set -g __vi_inner_objects (bind --preset -M default | string match -r '^bind --preset (?:-m \S+ )?[dcy],i(?:,\S+)? .*')
        for line in $__vi_inner_objects
            set -l key (string replace -r '^bind --preset (?:-m \S+ )?([dcy],i(?:,\S+)?) .*' '$1' -- $line)
            bind -M default -e (string replace ',i' ',l' -- $key) 2>/dev/null
            if test "$layout" = colemak
                bind --preset -M default -e $key 2>/dev/null
                eval (string replace -r '^bind --preset ((?:-m \S+ )?[dcy]),i' 'bind $1,l' -- $line)
            else
                eval $line
            end
        end
    end

    # clipboard paste / yank. fish finds wl-copy, xclip, etc. on its own
    bind -M default p fish_clipboard_paste
    bind -M default yy fish_clipboard_copy
end

function setc --description 'set the vim layout to colemak'
    echo colemak > $LAYOUT_FILE
    set_vim
    echo "changed layout to colemak-dh"
end

function setq --description 'set the vim layout to qwerty'
    echo qwerty > $LAYOUT_FILE
    set_vim
    echo "changed layout to qwerty"
end

# fish calls fish_user_key_bindings after loading the vi presets, so our binds go on top.
# it has to be defined before fish_key_bindings is set
function fish_user_key_bindings
    set_vim
    # history search. the vi presets leave ctrl-r unbound in insert mode (it's redo in normal)
    bind -M insert ctrl-r history-pager
    # <leader>fh in normal mode, like nvim. -m insert so typing filters the list, and
    # repaint-mode so starship redraws its prompt for insert mode
    bind -M default -m insert space,f,h history-pager repaint-mode
end
if test "$__fish_active_key_bindings" = fish_vi_key_bindings
    # re-sourced (src): fish only reloads the binds when fish_key_bindings changes ,
    # and it's already set , so apply ours directly
    fish_user_key_bindings
else
    set -g fish_key_bindings fish_vi_key_bindings
end
# //==========================================//
# //==========================================//
#
# //================ python ==================//
# //==========================================//
function actvenv --description 'activate venv <name> from $envdir'
    # has to be a function since it changes this shell. the shared lookup logic is in
    # the venvpath script
    if set -q VIRTUAL_ENV
        echo "in a virtual environment already at: $VIRTUAL_ENV. deactivate first."
    end
    set -l bin (venvpath $argv[1]); or return 1
    source $bin/activate.fish
end
# //==========================================//
# //==========================================//
#
# //================= script =================//
# //==========================================//
# anything that needs to be run at the end
welcome
