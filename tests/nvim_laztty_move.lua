-- nvim --headless --clean -l tests/nvim_laztty_move.lua  (from the repository root)
-- Neovim without smart-splits moves between its windows and, at the layout edge, asks laztty
-- for the next pane with the NVIM_MOVE user var; laztty.lua turns that into a pane move.

-- Neovim side ---------------------------------------------------------------
vim.env.LAZTTY_PANE_ID = nil -- smart-splits inactive, as over SSH
local sent = {}
vim.api.nvim_ui_send = function(seq)
	local name, value = seq:match("^\27%]1337;SetUserVar=([%w_]+)=([%w+/=]*)\7$")
	assert(name, "not a SetUserVar sequence: " .. vim.inspect(seq))
	table.insert(sent, { name = name, value = vim.base64.decode(value) })
end
dofile("dot_config/nvim/lua/plugins/laztty-smart-splits.lua")

local function press(key)
	vim.api.nvim_feedkeys(vim.keycode("<C-" .. key .. ">"), "x", false)
end

vim.cmd("vsplit")
local left = vim.api.nvim_get_current_win()
press("l")
assert(vim.api.nvim_get_current_win() ~= left, "<C-l> should move to the right window")
assert(#sent == 0, "a move inside Neovim must not reach laztty")

press("l") -- right edge
assert(#sent == 1 and sent[1].name == "NVIM_MOVE", vim.inspect(sent))
assert(sent[1].value:match("^Right:%d+$"), sent[1].value)
press("l")
assert(sent[2].value ~= sent[1].value, "repeated requests must differ")

vim.api.nvim_exec_autocmds("VimEnter", {})
assert(sent[#sent].name == "IS_NVIM" and sent[#sent].value == "true")
vim.api.nvim_exec_autocmds("VimLeavePre", {})
assert(sent[#sent].name == "IS_NVIM" and sent[#sent].value == "")

-- laztty side -----------------------------------------------------------------
local handlers = {}
local action = setmetatable({}, {
	__index = function(_, name)
		return function(arg)
			return { name = name, arg = arg }
		end
	end,
})
package.loaded.laztty = {
	action = action,
	config_builder = function()
		return { colors = {}, keys = {} }
	end,
	font = function(family)
		return family
	end,
	keymap = { set = function() end },
	on_user_var_set = function(name, handler)
		handlers[name] = handler
	end,
	on_command_finished = function() end,
}
dofile("dot_config/laztty/laztty.lua")
local move = assert(handlers.NVIM_MOVE, "laztty.lua must handle NVIM_MOVE")
local result = move({ pane_id = 1, name = "NVIM_MOVE", value = "Down:7" })
assert(result.name == "ActivatePaneDirection" and result.arg == "Down", vim.inspect(result))
assert(move({ pane_id = 1, name = "NVIM_MOVE", value = "Sideways:1" }) == nil)

print("LAZTTY_MOVE_OK")
