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

-- laztty keeps <C-hjkl> for its own panes unless the pane's IS_NVIM user var is set.
-- Without smart-splits (over SSH, in WSL) mark the pane here, so the keys reach the
-- window mappings in init.lua.
if not active then
	local function mark(on)
		pcall(vim.api.nvim_ui_send, ("\27]1337;SetUserVar=IS_NVIM=%s\7"):format(on and "dHJ1ZQ==" or ""))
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
