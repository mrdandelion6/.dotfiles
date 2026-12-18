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

config.font_dirs = { wezterm.home_dir .. '/.local/share/fonts' }
config.font = wezterm.font_with_fallback {
  { family = '3270 Nerd Font', weight = 400 },
  'SixNvimIcons',
}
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

-- dark mode while see-through (ctrl+shift+b): the top bar matches the terminal's
-- black and its titles are bright, the default dim titles are hard to read on
-- what shows through
local dark_see_through_colors = {
  cursor_bg = dark_colors.cursor_bg,
  cursor_fg = dark_colors.cursor_fg,
  cursor_border = dark_colors.cursor_border,
  -- clear backgrounds, so only the see-through layer shows and the bar matches the
  -- terminal exactly (a black one would stack on the layer and look darker)
  tab_bar = {
    background = 'rgba(0,0,0,0)',
    active_tab = { bg_color = 'rgba(0,0,0,0)', fg_color = '#ffffff' },
    inactive_tab = { bg_color = 'rgba(0,0,0,0)', fg_color = '#c8c8c8' },
    inactive_tab_hover = { bg_color = '#202020', fg_color = '#ffffff' },
    new_tab = { bg_color = 'rgba(0,0,0,0)', fg_color = '#e8e9eb' },
    new_tab_hover = { bg_color = '#202020', fg_color = '#ffffff' },
  },
}

-- the colors for a mode, see-through or not
local function colors_for(mode, transparent)
  if mode == 'light' then
    return white_colors
  end
  return transparent and dark_see_through_colors or dark_colors
end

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

-- finds the nvims under the given ttys and runs the lua in $1 in each one, through its
-- server socket ($XDG_RUNTIME_DIR/nvim.<pid>.0). a tty running a tmux client counts
-- every pane of the session it shows, since tmux's panes aren't children of the client
local nvim_lua_script = [=[
lua=$1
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
    nvim --server "$socket" --remote-expr "luaeval(\"$lua\")" >/dev/null 2>&1 &
  fi
done
wait
]=]

-- runs `lua` (no double quotes) in every nvim in the given wezterm windows
local function run_in_nvims(windows, lua)
  local args = { 'bash', '-c', nvim_lua_script, 'nvim-lua', lua }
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
-- dark and light mode are claude's own dark and light themes, with the background
-- behind your sent messages set to the terminal's black / white so it blends in
local claude_theme_dir = wezterm.home_dir .. '/.claude/themes'
local claude_themes = {
  dark = '{ "name": "WezTerm (follows ctrl+shift+o)", "base": "dark", '
    .. '"overrides": { "userMessageBackground": "#000000" } }\n',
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
  return (window:get_config_overrides() or {}).background ~= nil
end

-- the see-through background: one 80% layer of the mode's color over the whole window.
-- unlike window_background_opacity it covers the top bar too, which otherwise only
-- gets text_background_opacity and looks much lighter than the terminal
local function see_through_background(mode)
  local color = mode == 'light' and '#ffffff' or '#000000'
  return { { source = { Color = color }, width = '100%', height = '100%', opacity = 0.8 } }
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
        local transparent = is_transparent(window)
        overrides.colors = colors_for(mode, transparent)
        overrides.background = transparent and see_through_background(mode) or nil
        window:set_config_overrides(overrides)
      end
      run_in_nvims(windows, string.format("require('core.theme.switch').set('%s')", mode))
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
      overrides.background = transparent and see_through_background(saved_mode()) or nil
      overrides.window_background_opacity = nil -- left on by an older version
      -- text with its own background color (claude's sent messages, nvim's statusline
      -- and selections ...) is drawn on top of the see-through window, so the two
      -- stack: 0.25 on top of 0.8 comes out about 85% solid, a faint box. it's solid
      -- otherwise (about 96% with 0.8 on 0.8)
      overrides.text_background_opacity = transparent and 0.25 or nil
      overrides.kde_window_background_blur = nil -- clears blur left on by an older version
      overrides.colors = colors_for(saved_mode(), transparent)
      window:set_config_overrides(overrides)
      -- nvim's statusline drops its triangles while see-through, they can't fade
      run_in_nvims({ window }, string.format("require('core.theme.switch').set_transparent(%s)", transparent))
    end),
  },
}

return config
