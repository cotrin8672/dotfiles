local laztty = require 'laztty'
local config = laztty.config_builder()

config.default_prog = { 'nu' }
config.color_output = 'always'
config.font = laztty.font 'UDEV Gothic 35NFLG'
config.font_size = 11
config.synthetic_bold = true
config.window_decorations = 'RESIZE'
config.win32_system_backdrop = 'Acrylic'
config.window_background_opacity = 0
config.start_maximized = true
config.show_status_line = true
config.initial_cols = 80
config.initial_rows = 25
config.default_cursor_style = 'BlinkingBlock'
config.cursor_blink_rate = 500
config.report_unmodified_auxiliary_buttons = false

config.colors = {
  foreground = '#ffffff', background = '#16181a',
  cursor_fg = '#16181a', cursor_bg = '#ffffff', cursor_border = '#ffffff',
  compose_cursor = '#ffbd5e',
  selection_fg = '#ffffff', selection_bg = '#3c4048',
  ansi = { '#16181a', '#ff6e5e', '#5eff6c', '#f1ff5e', '#5ea1ff', '#bd5eff', '#5ef1ff', '#ffffff' },
  brights = { '#3c4048', '#ff6e5e', '#5eff6c', '#f1ff5e', '#5ea1ff', '#bd5eff', '#5ef1ff', '#ffffff' },
}

config.leader = { key = 'q', mods = 'CTRL', timeout_milliseconds = 1000 }
config.keys = {
  { key = 'x', mods = 'LEADER', action = laztty.action.CloseCurrentPane { confirm = true } },
  { key = 'p', mods = 'CTRL|SHIFT', action = laztty.action.ActivateCommandPalette },
  { key = 'r', mods = 'CTRL|SHIFT', action = laztty.action.ReloadConfiguration },
  { key = 'c', mods = 'CTRL', action = laztty.action.CopyOrInterrupt },
  -- Ctrl+V goes to the pane: pi reads the clipboard itself (text and images); laztty's paste is text-only.
  { key = 'v', mods = 'CTRL|SHIFT', action = laztty.action.PasteFrom('Clipboard') },
  { key = 'Enter', mods = 'SHIFT', action = laztty.action.SendString('\n') },
  { key = '+', mods = 'CTRL', action = laztty.action.IncreaseFontSize },
  { key = '=', mods = 'CTRL', action = laztty.action.IncreaseFontSize },
  { key = '-', mods = 'CTRL', action = laztty.action.DecreaseFontSize },
  { key = '0', mods = 'CTRL', action = laztty.action.ResetFontSize },
  { key = 'n', mods = 'CTRL|SHIFT', action = laztty.action.ToggleFullScreen },
  { key = 'b', mods = 'CTRL|SHIFT', action = laztty.action.ToggleBackdrop },
  { key = 'Tab', mods = 'CTRL', action = laztty.action.ActivateTabRelative(1) },
  { key = 'Tab', mods = 'CTRL|SHIFT', action = laztty.action.ActivateTabRelative(-1) },
}

if laztty.action.SplitPane then
  table.insert(config.keys, { key = 't', mods = 'CTRL|SHIFT', action = laztty.action.SpawnTab 'CurrentPaneDomain' })
  config.colors.split = '#7b8496'
  local resize = {}
  for key, direction in pairs({ h = 'Left', j = 'Down', k = 'Up', l = 'Right' }) do
    table.insert(config.keys, { key = key, mods = 'LEADER', action = laztty.action.SplitPane { direction = direction } })
    laztty.keymap.set('<C-' .. key .. '>', function(event)
      if event.user_vars.IS_NVIM == 'true' then
        return nil -- Let smart-splits handle both Neovim windows and pane boundaries.
      end
      return laztty.action.ActivatePaneDirection(direction)
    end)
    table.insert(resize, { key = key, action = laztty.action.AdjustPaneSize { direction, 1 } })
  end
  -- Neovim without smart-splits (over SSH, in WSL) asks for the next pane at its layout edge
  -- with NVIM_MOVE = "<Direction>:<counter>" (see nvim/lua/plugins/laztty-smart-splits.lua).
  if laztty.on_user_var_set then
    local directions = { Left = true, Right = true, Up = true, Down = true }
    laztty.on_user_var_set('NVIM_MOVE', function(event)
      local direction = event.value:match('^(%a+):')
      if directions[direction] then
        return laztty.action.ActivatePaneDirection(direction)
      end
    end)
  end
  table.insert(resize, { key = 'Enter', action = laztty.action.PopKeyTable })
  table.insert(resize, { key = 'Escape', action = laztty.action.PopKeyTable })
  config.key_tables = { resize_mode = resize }
  table.insert(config.keys, { key = 's', mods = 'LEADER', action = laztty.action.ActivateKeyTable { name = 'resize_mode', one_shot = false } })
end

return config
