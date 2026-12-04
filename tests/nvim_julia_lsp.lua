-- nvim --headless --clean -i NONE -n -l tests/nvim_julia_lsp.lua
vim.opt.rtp:prepend(vim.fn.fnamemodify("dot_config/nvim", ":p"):gsub("[/\\]$", ""))
package.loaded["config.matlab.toolchain"] = { clang_include_flag = function() end }
local has = vim.fn.has
for _, windows in ipairs({ false, true }) do
	vim.fn.has = function(feature)
		if feature == "win32" then
			return windows and 1 or 0
		end
		return has(feature)
	end
	local configured, enabled = {}, {}
	vim.lsp.config = function(name, config)
		configured[name] = config
	end
	vim.lsp.enable = function(servers)
		enabled = servers
	end
	require("plugins.lsp").config()

	assert(vim.tbl_contains(enabled, "jetls"), "JETLS must be enabled")
	assert(not vim.tbl_contains(enabled, "julials"), "LanguageServer.jl must not start alongside JETLS")
	local config = assert(configured.jetls)
	local jetls = vim.fn.expand("~/.julia/bin/jetls")
	local expected = windows and { "cmd.exe", "/d", "/c", jetls .. ".bat", "serve" } or { jetls, "serve" }
	assert(vim.deep_equal(config.cmd, expected), "JETLS must use the Pkg.Apps launcher")
	assert(vim.deep_equal(config.filetypes, { "julia" }))
	assert(vim.tbl_contains(config.root_markers, "JuliaProject.toml"))
	assert(vim.tbl_contains(config.root_markers, ".git"))
	assert(config.capabilities.textDocument.completion.completionItem.snippetSupport)
	assert(config.capabilities.textDocument.inlayHint.dynamicRegistration == false, "JETLS must advertise inlay hints before LspAttach")
	assert(config.capabilities.workspace.didChangeWatchedFiles.dynamicRegistration == false)
end
print("JULIA_JETLS_CONFIG_OK")
