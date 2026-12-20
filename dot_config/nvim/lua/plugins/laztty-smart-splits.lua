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

return {
	"smart-splits-nvim/smart-splits.nvim",
	version = "^3.0.0",
	cond = runtime ~= nil and vim.env.LAZTTY_PANE_ID ~= nil,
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
