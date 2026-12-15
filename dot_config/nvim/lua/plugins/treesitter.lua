local parsers = {
	"bash",
	"css",
	"html",
	"java",
	"javascript",
	"json",
	"julia",
	"kotlin",
	"lua",
	"markdown",
	"markdown_inline",
	"nix",
	"nu",
	"rust",
	"toml",
	"tsx",
	"typescript",
	"zsh",
	"latex",
	"matlab",
}

return {
	"nvim-treesitter/nvim-treesitter",
	lazy = false,
	priority = 1000,
	build = ":TSUpdate",
	config = function()
		local treesitter = require("nvim-treesitter")

		treesitter.setup({
			install_dir = vim.fn.stdpath("data") .. "/site",
		})
		-- Neovim can detect LaTeX documents with multiline preambles as plaintex.
		vim.treesitter.language.register("latex", { "tex", "plaintex" })

		local group = vim.api.nvim_create_augroup("NvimTreesitter", { clear = true })

		local function start(buf)
			pcall(vim.treesitter.start, buf)
			-- indent/julia.vim reads syntax groups to skip `end` inside `a[2:end]`.
			if vim.bo[buf].filetype == "julia" then
				vim.bo[buf].syntax = "ON"
			end
		end

		vim.api.nvim_create_autocmd("FileType", {
			group = group,
			callback = function(event)
				start(event.buf)
			end,
		})

		local function start_unhighlighted_buffers()
			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				if vim.api.nvim_buf_is_loaded(buf)
					and vim.bo[buf].filetype ~= ""
					and not vim.treesitter.highlighter.active[buf]
				then
					start(buf)
				end
			end
		end

		vim.schedule(function()
			start_unhighlighted_buffers()
			-- A buffer may already be open when its parser finishes installing.
			treesitter.install(parsers):await(vim.schedule_wrap(start_unhighlighted_buffers))
		end)
	end,
}
