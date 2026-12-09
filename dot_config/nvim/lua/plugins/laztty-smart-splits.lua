local exe = vim.env.LAZTTY_EXE
local runtime = exe and vim.fs.joinpath(vim.fs.dirname(exe), "integrations", "neovim")

return {
	"smart-splits-nvim/smart-splits.nvim",
	version = "^3.0.0",
	cond = runtime ~= nil
		and vim.env.LAZTTY_PANE_ID ~= nil
		and vim.uv.fs_stat(vim.fs.joinpath(runtime, "lua", "laztty", "smart_splits.lua")) ~= nil,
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
