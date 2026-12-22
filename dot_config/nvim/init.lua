vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.loaded_matchit = 1
vim.g.loaded_gzip = 1
vim.g.loaded_zipPlugin = 1
vim.g.loaded_tarPlugin = 1
vim.g.loaded_tutor_mode_plugin = 1
vim.g.loaded_2html_plugin = 1
vim.g.loaded_spellfile_plugin = 1
vim.g.loaded_remote_plugins = 1
vim.g.loaded_man = 1
vim.g.loaded_matchparen = 1
vim.g.loaded_nvim_net_plugin = 1
vim.g.loaded_shada_plugin = 1
vim.g.loaded_node_provider = 1
vim.g.loaded_python3_provider = 1
vim.g.loaded_ruby_provider = 1
vim.g.loaded_perl_provider = 1
vim.g.termfeatures = vim.tbl_extend("force", vim.g.termfeatures or {}, { osc52 = false })
if vim.loader then
	vim.loader.enable()
end

vim.g.mapleader = " "
vim.g.maplocalleader = " "

vim.keymap.set("i", "<M-s>", "<C-o>^", { desc = "Move to first non-blank character" })
vim.keymap.set("i", "<M-e>", "<End>", { desc = "Move to end of line" })
-- <CR> rather than <C-o>o so endwise sees the newline.
vim.keymap.set("i", "<M-o>", "<C-g>u<End><CR>", { desc = "Open line below" })
vim.keymap.set("n", "<M-m>", "`", { desc = "Jump to mark line" })
vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "Move to left window" })
vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "Move to lower window" })
vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "Move to upper window" })
vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "Move to right window" })
vim.keymap.set("n", "<C-w>", "<Cmd>update<CR>", { desc = "Write if modified" })
vim.keymap.set("n", "<leader>W", "<Cmd>wall<CR>", { desc = "Write all modified buffers" })
for _, key in ipairs({ "j", "k" }) do
	vim.keymap.set({ "n", "x" }, key, function()
		local mode = vim.fn.mode()
		if vim.v.count == 0 and vim.wo.wrap and (mode == "n" or mode == "v") then
			return "g" .. key
		end
		return key
	end, { expr = true, desc = "Move by display line when wrapping" })
end
vim.keymap.set("n", ";", ":", { desc = "Command-line mode" })
vim.keymap.set({ "n", "i", "v", "c", "t" }, "<RightMouse>", "<Nop>", { silent = true })
vim.keymap.set({ "n", "i", "v", "c", "t" }, "<MiddleMouse>", "<Nop>", { silent = true })
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "matlab", "rust" },
	callback = function(args)
		vim.keymap.set("i", "<M-;>", "<End>;", { buffer = args.buf, desc = "Append semicolon at line end" })
	end,
})

local float = require("shared.float")

vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.termguicolors = true
vim.opt.signcolumn = "yes"
vim.opt.clipboard = ""
-- No X/Wayland display (e.g. over SSH): copy/paste through the terminal with OSC 52.
if
	vim.fn.has("win32") == 0
	and vim.fn.has("mac") == 0
	and (vim.env.WAYLAND_DISPLAY or "") == ""
	and (vim.env.DISPLAY or "") == ""
then
	local osc52 = require("vim.ui.clipboard.osc52")
	vim.g.clipboard = {
		name = "OSC 52",
		copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
		paste = { ["+"] = osc52.paste("+"), ["*"] = osc52.paste("*") },
	}
end
vim.opt.laststatus = 3
vim.opt.expandtab = true
vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.autoindent = true
vim.opt.smartindent = true
vim.opt.copyindent = true
vim.opt.preserveindent = true
vim.opt.winborder = "rounded"
vim.opt.pumborder = "rounded"
vim.opt.cmdheight = 0
vim.opt.cursorline = true
vim.opt.winblend = float.blend
vim.opt.belloff = "all"
vim.opt.errorbells = false
vim.opt.visualbell = false
vim.opt.shada = "'10,<5,s1,h"
vim.opt.scrolloff = 10
vim.opt.wrap = true
vim.opt.linebreak = true
vim.opt.breakindent = true
vim.opt.fillchars.eob = " "
vim.opt.fillchars:append({ diff = "░" })
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.virtualedit = "block"
vim.opt.autoread = true
vim.opt.sessionoptions:remove({ "blank", "terminal" })
vim.o.showtabline = 2

require("vim._core.ui2").enable()

local indent_group = vim.api.nvim_create_augroup("IndentDefaults", { clear = true })

local function set_indent(width)
	return function()
		vim.bo.expandtab = true
		vim.bo.tabstop = width
		vim.bo.softtabstop = width
		vim.bo.shiftwidth = width
	end
end

vim.api.nvim_create_autocmd("FileType", {
	group = indent_group,
	pattern = {
		"bash",
		"css",
		"html",
		"javascript",
		"javascriptreact",
		"json",
		"jsonc",
		"lua",
		"markdown",
		"nix",
		"sh",
		"toml",
		"typescript",
		"typescriptreact",
		"zsh",
	},
	callback = set_indent(2),
})

vim.api.nvim_create_autocmd("FileType", {
	group = indent_group,
	pattern = {
		"java",
		"kotlin",
		"nu",
		"rust",
	},
	callback = set_indent(4),
})

vim.api.nvim_create_autocmd({ "WinEnter", "FocusGained", "BufEnter" }, {
	pattern = "*",
	command = "checktime",
})

vim.api.nvim_create_autocmd("BufWritePre", {
	pattern = { "*.kt", "*.kts" },
	command = [[silent %s/\r$//e]],
})

require("shared.java_kotlin_package").setup()
require("config.matlab").setup()
if vim.fn.has("win32") == 1 then
	require("config.zenhan").setup()
end

local lazy_file_group = vim.api.nvim_create_augroup("LazyFile", { clear = true })

local function paint_buffer_early(buf)
	if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
		return
	end

	local name = vim.api.nvim_buf_get_name(buf)
	local size = name == "" and -1 or vim.fn.getfsize(name)
	if vim.bo[buf].filetype ~= "bigfile" and (size < 0 or size <= 1024 * 1024) then
		local filetype = vim.filetype.match({ buf = buf })
		if filetype and vim.bo[buf].syntax == "" and not vim.treesitter.highlighter.active[buf] then
			pcall(vim.cmd, "syntax enable")
			pcall(function()
				vim.bo[buf].syntax = filetype
			end)
		end
	end

	-- BufReadPost runs before the first normal redraw. Flush the file contents
	-- and basic syntax now so later plugin loading cannot leave a blank frame or
	-- unhighlighted text on screen.
	vim.cmd("redraw")
end

vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
	group = lazy_file_group,
	once = true,
	callback = function(args)
		vim.schedule(function()
			if vim.api.nvim_buf_is_valid(args.buf) then
				paint_buffer_early(args.buf)
				vim.api.nvim_exec_autocmds("User", {
					pattern = "LazyFile",
					modeline = false,
					data = { buf = args.buf },
				})
			end
		end)
	end,
})

vim.api.nvim_create_autocmd("User", {
	pattern = "VeryLazy",
	once = true,
	callback = function()
		require("ui.cursor_mode").setup()
	end,
})

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(lazypath) then
	local result = vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable",
		lazypath,
	})
	if vim.v.shell_error ~= 0 then
		error("Failed to bootstrap lazy.nvim:\n" .. result)
	end
end

vim.opt.rtp:prepend(lazypath)

require("lazy").setup("plugins", {
	install = { missing = true },
	checker = { enabled = false },
	change_detection = { enabled = false },
	performance = {
		rtp = {
			disabled_plugins = {
				"gzip",
				"man",
				"matchit",
				"matchparen",
				"net",
				"netrwPlugin",
				"rplugin",
				"shada",
				"spellfile",
				"tarPlugin",
				"tohtml",
				"tutor",
				"zipPlugin",
			},
		},
	},
})
