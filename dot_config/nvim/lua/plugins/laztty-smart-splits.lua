-- laztty 0.5 runs a copy of laztty.exe from %LOCALAPPDATA%\laztty\runtimes without integrations/,
-- so fall back to the Scoop install.
local exe = vim.env.LAZTTY_EXE
local runtime
for _, dir in ipairs({
	exe and vim.fs.joinpath(vim.fs.dirname(exe), "integrations", "neovim") or "",
	vim.fn.expand("~/scoop/apps/laztty/current/integrations/neovim"),
}) do
	if dir ~= "" and vim.uv.fs_stat(vim.fs.joinpath(dir, "lua", "laztty", "smart_splits.lua")) then
		runtime = dir
		break
	end
end

local active = runtime ~= nil and vim.env.LAZTTY_PANE_ID ~= nil

-- Without smart-splits (over SSH, in WSL) laztty's control helper is out of reach, so talk
-- to laztty with OSC 1337 user vars, which travel through SSH like any terminal output:
-- IS_NVIM makes laztty leave <C-hjkl> to Neovim, and at the edge of the Neovim layout
-- NVIM_MOVE asks laztty to focus the next pane (on_user_var_set in laztty.lua).
if not active then
	local function set_user_var(name, value)
		pcall(vim.api.nvim_ui_send, ("\27]1337;SetUserVar=%s=%s\7"):format(name, vim.base64.encode(value)))
	end
	local function mark(on)
		set_user_var("IS_NVIM", on and "true" or "")
	end
	local seq = 0
	for key, direction in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
		vim.keymap.set("n", "<C-" .. key .. ">", function()
			if vim.fn.winnr(key) ~= vim.fn.winnr() then
				vim.cmd.wincmd(key)
			else
				-- The counter makes every request a new value, even for the same direction.
				seq = seq + 1
				set_user_var("NVIM_MOVE", direction .. ":" .. seq)
			end
		end, { desc = "Move to " .. direction:lower() .. " window or laztty pane" })
	end
	local group = vim.api.nvim_create_augroup("LazttyPaneMarker", { clear = true })
	vim.api.nvim_create_autocmd({ "VimEnter", "VimResume" }, {
		group = group,
		callback = function()
			mark(true)
		end,
	})
	vim.api.nvim_create_autocmd({ "VimSuspend", "VimLeavePre" }, {
		group = group,
		callback = function()
			mark(false)
		end,
	})
end

return {
	"smart-splits-nvim/smart-splits.nvim",
	version = "^3.0.0",
	cond = active,
	lazy = false,
	opts = {
		move = { at_edge = "stop" },
		resize = { amount = 1 },
		mux = { backend = "laztty.smart_splits" },
	},
	config = function(_, opts)
		vim.opt.runtimepath:prepend(runtime)
		require("smart-splits").setup(opts)

		vim.keymap.set("n", "<C-h>", "<Cmd>SmartCursorMoveLeft<CR>", { desc = "Move to left split" })
		vim.keymap.set("n", "<C-j>", "<Cmd>SmartCursorMoveDown<CR>", { desc = "Move to lower split" })
		vim.keymap.set("n", "<C-k>", "<Cmd>SmartCursorMoveUp<CR>", { desc = "Move to upper split" })
		vim.keymap.set("n", "<C-l>", "<Cmd>SmartCursorMoveRight<CR>", { desc = "Move to right split" })
	end,
}
