return {
	"AlexandrosAlexiou/kotlin.nvim",
	ft = { "kotlin" },
	dependencies = {
		"neovim/nvim-lspconfig",
		"stevearc/oil.nvim",
		"folke/trouble.nvim",
	},
	init = function()
		vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
			group = vim.api.nvim_create_augroup("McdevKotlinWorkspace", { clear = true }),
			pattern = { "*.kt", "*.kts" },
			callback = function(event)
				if require("config.mcdev").root(event.buf) then
					vim.b[event.buf].disable_kotlin_lsp = true
				end
			end,
		})
	end,
	config = function()
		local kotlin = require("kotlin")
		local start = kotlin.setup_kotlin_lsp
		kotlin.setup_kotlin_lsp = function(opts)
			-- kotlin.nvim checks the buffer flag in its root resolver. Skip its
			-- global disable path when opening a mod alongside another project.
			if not require("config.mcdev").root(vim.api.nvim_get_current_buf()) then
				return start(opts)
			end
		end
		kotlin.setup({
			root_markers = {
				"gradlew",
				".git",
				"mvnw",
				"settings.gradle",
				"settings.gradle.kts",
			},
			jdk_for_symbol_resolution = os.getenv("JAVA_HOME"),
			java_files = false,
			jvm_args = {
				"-Xmx4g",
			},
			inlay_hints = {
				enabled = true,
			},
			file_templates = {
				enabled = false,
			},
		})
	end,
}
