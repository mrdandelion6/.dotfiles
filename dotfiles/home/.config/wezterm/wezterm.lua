local wezterm = require 'wezterm'
local config = {}

-- use the config_builder which will help provide clearer error messages
if wezterm.config_builder then
  config = wezterm.config_builder()
end

config.window_decorations = 'INTEGRATED_BUTTONS | RESIZE'
config.enable_tab_bar = true
config.enable_wayland = false

config.colors = {
  cursor_bg = '#ffffff',
  cursor_fg = '#0C0C0C',
  cursor_border = '#ffffff',
  tab_bar = {
    background = '#0d0e12',
    new_tab = {
      bg_color = '#040505',
      fg_color = '#e8e9eb',
    },
  },
}

config.window_background_opacity = 1.0

config.window_padding = {
  left = 8,
  right = 8,
  top = 8,
  bottom = 8,
}

config.font = wezterm.font('3270 Nerd Font', { weight = 400 })
config.font_size = 13.0
config.font_rasterizer = 'FreeType'
config.freetype_render_target = 'HorizontalLcd'
config.initial_cols = 105
config.initial_rows = 34

config.window_frame = {
  active_titlebar_bg = '#ffffff',
}

config.use_fancy_tab_bar = false
config.hide_tab_bar_if_only_one_tab = false

config.cursor_blink_rate = 500
config.cursor_blink_ease_in = 'Linear'
config.cursor_blink_ease_out = 'Linear'
config.default_cursor_style = 'BlinkingBlock'
config.window_close_confirmation = 'NeverPrompt'

config.launch_menu = {
  {
    label = 'Bash',
    args = { 'bash' },
  },
  {
    label = 'Zsh',
    args = { 'zsh' },
  },
}

config.freetype_load_flags = 'NO_HINTING'
config.max_fps = 144

-- LIGHT MODE ---------------------------------------------------------------------
-- ctrl+shift+o switches between dark mode (the normal black background) and light
-- mode (white), in every wezterm window at once. it also switches every nvim running
-- in them, tmux panes included, to its light / dark theme (lua/core/theme/switch.lua
-- in the nvim config), and claude code's theme (see set_claude_theme below). the mode
-- is saved, so wezterm starts in the last one and stays in step with nvim and claude
-- (tmux keeps those running when wezterm restarts).
-- ctrl+shift+b makes the background see-through (no blur), in either mode.

-- white background with black text
local white_colors = {
  background = '#ffffff',
  foreground = '#000000',
  cursor_bg = '#000000',
  cursor_fg = '#ffffff',
  cursor_border = '#000000',
  selection_bg = '#c0c0c0',
  selection_fg = '#000000',
  -- the bar at the top (tabs and window buttons): light gray, the current tab white
  tab_bar = {
    background = '#e6e6e9',
    active_tab = { bg_color = '#ffffff', fg_color = '#000000' },
    inactive_tab = { bg_color = '#e6e6e9', fg_color = '#555555' },
    inactive_tab_hover = { bg_color = '#d5d8e0', fg_color = '#000000' },
    new_tab = { bg_color = '#e6e6e9', fg_color = '#000000' },
    new_tab_hover = { bg_color = '#d5d8e0', fg_color = '#000000' },
  },
}

local dark_colors = config.colors

-- the saved mode, 'light' or 'dark'
local mode_file = wezterm.home_dir .. '/.local/state/wezterm-mode'

local function saved_mode()
  local file = io.open(mode_file, 'r')
  if not file then
    return 'dark'
  end
  local mode = file:read '*l'
  file:close()
  return mode == 'light' and 'light' or 'dark'
end

local function save_mode(mode)
  local file = io.open(mode_file, 'w')
  if file then
    file:write(mode .. '\n')
    file:close()
  end
end

-- start in the saved mode
if saved_mode() == 'light' then
  config.colors = white_colors
end

-- finds the nvims under the given ttys and tells each one to switch to $1 ('light' or
-- 'dark') through its server socket ($XDG_RUNTIME_DIR/nvim.<pid>.0). a tty running a
-- tmux client counts every pane of the session it shows, since tmux's panes aren't
-- children of the client
local nvim_theme_script = [=[
mode=$1
shift
runtime=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
roots=()
for tty in "$@"; do
  roots+=($(ps -t "${tty#/dev/}" -o pid= 2>/dev/null))
  if session=$(tmux display-message -p -c "$tty" '#{session_id}' 2>/dev/null) && [ -n "$session" ]; then
    roots+=($(tmux list-panes -s -t "$session" -F '#{pane_pid}'))
  fi
done
[ ${#roots[@]} -eq 0 ] && exit 0
# every process under one of the roots
pids=$(ps -e -o pid=,ppid= | awk -v roots="${roots[*]}" '
  BEGIN { n = split(roots, r, " "); for (i = 1; i <= n; i++) want[r[i]] = 1 }
  { parent[$1] = $2 }
  END { for (p in parent) { q = p; while (q > 1) { if (q in want) { print p; break }; q = parent[q] } } }')
for pid in $pids; do
  socket="$runtime/nvim.$pid.0"
  if [ -S "$socket" ]; then
    nvim --server "$socket" --remote-expr "luaeval(\"require('core.theme.switch').set(_A)\", '$mode')" >/dev/null 2>&1 &
  fi
done
wait
]=]

local function set_nvim_theme(windows, mode)
  local args = { 'bash', '-c', nvim_theme_script, 'nvim-theme', mode }
  for _, window in ipairs(windows) do
    for _, tab in ipairs(window:mux_window():tabs()) do
      for _, pane in ipairs(tab:panes()) do
        local tty = pane:get_tty_name()
        if tty then
          table.insert(args, tty)
        end
      end
    end
  end
  wezterm.background_child_process(args)
end

-- claude code's theme, a custom one (~/.claude/themes/wezterm.json, picked in
-- ~/.claude/settings.json as custom:wezterm) that this rewrites on every switch.
-- claude reloads the file when it changes, so every claude follows the last switch.
-- dark mode is claude's own dark theme. LIGHT MODE is its light theme, with the
-- background behind your sent messages set to the terminal's white so it blends in
local claude_theme_dir = wezterm.home_dir .. '/.claude/themes'
local claude_themes = {
  dark = '{ "name": "WezTerm (follows ctrl+shift+o)", "base": "dark" }\n',
  light = '{ "name": "WezTerm (follows ctrl+shift+o)", "base": "light", '
    .. '"overrides": { "userMessageBackground": "#ffffff" } }\n',
}

local function set_claude_theme(mode)
  local file = io.open(claude_theme_dir .. '/wezterm.json', 'w')
  if not file then
    return -- no ~/.claude/themes, claude isn't set up here
  end
  file:write(claude_themes[mode])
  file:close()
end

local function is_transparent(window)
  return (window:get_config_overrides() or {}).window_background_opacity ~= nil
end

config.keys = {
  {
    key = 'Enter',
    mods = 'ALT',
    action = wezterm.action_callback(function(window, _)
      local overrides = window:get_config_overrides() or {}
      local going_fullscreen = not window:get_dimensions().is_full_screen
      overrides.enable_tab_bar = not going_fullscreen
      overrides.window_decorations = going_fullscreen and 'NONE' or 'INTEGRATED_BUTTONS | RESIZE'
      window:set_config_overrides(overrides)
      window:toggle_fullscreen()
    end),
  },
  {
    -- toggle light / dark mode everywhere: every wezterm window, the nvims in them, claude
    key = 'O',
    mods = 'CTRL|SHIFT',
    action = wezterm.action_callback(function(_, _)
      local mode = saved_mode() == 'light' and 'dark' or 'light'
      save_mode(mode)
      local windows = wezterm.gui.gui_windows()
      for _, window in ipairs(windows) do
        local overrides = window:get_config_overrides() or {}
        overrides.colors = mode == 'light' and white_colors or dark_colors
        window:set_config_overrides(overrides)
      end
      set_nvim_theme(windows, mode)
      set_claude_theme(mode)
    end),
  },
  {
    -- toggle see-through background
    key = 'B',
    mods = 'CTRL|SHIFT',
    action = wezterm.action_callback(function(window, _)
      local transparent = not is_transparent(window)
      local overrides = window:get_config_overrides() or {}
      overrides.window_background_opacity = transparent and 0.8 or nil
      overrides.kde_window_background_blur = nil -- clears blur left on by an older version
      window:set_config_overrides(overrides)
    end),
  },
}

return config
