local parsers = {
	"bash",
	"c",
	"cpp",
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

		vim.schedule(function()
			treesitter.install(parsers)

			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].filetype ~= "" then
					start(buf)
				end
			end
		end)
	end,
}
