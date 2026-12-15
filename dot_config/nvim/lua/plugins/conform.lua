local function is_tex(ft)
	return ft == "tex" or ft == "plaintex"
end

return {
	"stevearc/conform.nvim",
	event = { "BufWritePre" },
	opts = {
		formatters = {
			["google-java-format"] = { prepend_args = { "--aosp" } },
			texres_fmt = {
				command = "texres",
				args = { "fmt", "--stdin", "--stdin-filename", "$FILENAME" },
				stdin = true,
			},
			runic = {
				command = vim.fn.has("win32") == 1 and "cmd.exe" or vim.fn.expand("~/.julia/bin/runic"),
				prepend_args = vim.fn.has("win32") == 1
					and { "/d", "/c", vim.fn.expand("~/.julia/bin/runic.bat") }
					or nil,
			},
		},
		formatters_by_ft = {
			tex = { "texres_fmt" },
			plaintex = { "texres_fmt" },
			java = { "google-java-format" },
			julia = { "runic", lsp_format = "never" },
			lua = { "stylua" },
			nix = { "alejandra" },
			css = { "prettier" },
			html = { "prettier" },
			javascript = { "prettier" },
			javascriptreact = { "prettier" },
			json = { "prettier" },
			jsonc = { "prettier" },
			markdown = { "prettier" },
			sh = { "shfmt" },
			bash = { "shfmt" },
			zsh = { "shfmt" },
			rust = { "rustfmt" },
			toml = { "taplo" },
			typescript = { "prettier" },
			typescriptreact = { "prettier" },
		},
		-- Java code actions contain positions that after-save formatting can invalidate.
		-- Julia formats before saving to avoid a second write on network shares.
		format_on_save = function(bufnr)
			local ft = vim.bo[bufnr].filetype
			if is_tex(ft) then
				return { timeout_ms = 3000, lsp_format = "never" }
			end
			if ft == "java" or ft == "julia" then
				return { timeout_ms = 2000, lsp_format = "never" }
			end
		end,
		format_after_save = function(bufnr)
			local ft = vim.bo[bufnr].filetype
			if ft == "java" or ft == "julia" or is_tex(ft) then
				return
			end
			return { lsp_format = "fallback" }, require("config.lint").format_started(bufnr)
		end,
	},
	config = function(_, opts)
		require("conform").setup(opts)
	end,
}
