local laztty = require 'laztty'
local config = laztty.config_builder()
local act, map = laztty.action, laztty.keymap

config.default_prog = { 'nu' }
config.color_output = 'always'
config.font = laztty.font 'UDEV Gothic 35NFLG'
config.font_size = 11
config.synthetic_bold = true
config.window_decorations = 'RESIZE'
config.win32_system_backdrop = 'Acrylic'
config.window_background_opacity = 0
config.start_maximized = true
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
  split = '#7b8496',
  ansi = { '#16181a', '#ff6e5e', '#5eff6c', '#f1ff5e', '#5ea1ff', '#bd5eff', '#5ef1ff', '#ffffff' },
  brights = { '#3c4048', '#ff6e5e', '#5eff6c', '#f1ff5e', '#5ea1ff', '#bd5eff', '#5ef1ff', '#ffffff' },
}

laztty.g.mapleader = '<C-q>'
laztty.o.timeoutlen = 1000

map.set('n', '<leader>x', act.close_current_pane { confirm = true })
map.set('n', '<C-S-p>', act.activate_command_palette())
map.set('n', '<C-S-r>', act.reload_configuration())
map.set('n', '<C-c>', act.copy_or_interrupt())
-- Ctrl+V goes to the pane: pi reads the clipboard itself (text and images); laztty's paste is text-only.
map.set('n', '<C-S-v>', act.paste_from('Clipboard'))
map.set('n', '<S-CR>', act.send_string('\n'))
map.set('n', '<C-+>', act.increase_font_size())
map.set('n', '<C-=>', act.increase_font_size())
map.set('n', '<C-->', act.decrease_font_size())
map.set('n', '<C-0>', act.reset_font_size())
map.set('n', '<C-S-n>', act.toggle_full_screen())
map.set('n', '<C-S-b>', act.toggle_backdrop())
map.set('n', '<C-Tab>', act.activate_tab_relative(1))
map.set('n', '<C-S-Tab>', act.activate_tab_relative(-1))
map.set('n', '<C-S-t>', act.spawn_tab())

for key, direction in pairs({ h = 'Left', j = 'Down', k = 'Up', l = 'Right' }) do
  map.set('n', '<leader>' .. key, act.split_pane { direction = direction })
  map.set('n', '<C-' .. key .. '>', function(event)
    if event.user_vars.IS_NVIM == 'true' then
      return nil -- Let smart-splits handle both Neovim windows and pane boundaries.
    end
    return act.activate_pane_direction(direction)
  end)
  map.set('resize_mode', key, act.adjust_pane_size(direction, 1))
end

-- Neovim without smart-splits (over SSH, in WSL) asks for the next pane at its layout edge
-- with NVIM_MOVE = "<Direction>:<counter>" (see nvim/lua/plugins/laztty-smart-splits.lua).
local directions = { Left = true, Right = true, Up = true, Down = true }
laztty.on_user_var_set('NVIM_MOVE', function(event)
  local direction = event.value:match('^(%a+):')
  if directions[direction] then
    return act.activate_pane_direction(direction)
  end
end)

map.set('resize_mode', '<CR>', act.pop_key_table())
map.set('resize_mode', '<Esc>', act.pop_key_table())
map.set('n', '<leader>s', act.activate_key_table { name = 'resize_mode', one_shot = false })

return config
