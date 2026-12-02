-- nvim --headless --clean -i NONE -n -l tests/nvim_inlay_hints.lua
vim.opt.rtp:prepend(vim.fn.fnamemodify("dot_config/nvim", ":p"):gsub("[/\\]$", ""))
package.loaded["config.matlab.toolchain"] = { clang_include_flag = function() end }
vim.lsp.enable = function() end
require("plugins.lsp").config()

assert(vim.lsp.config.lua_ls.settings.Lua.hint.enable)
local preferences = vim.lsp.config.ts_ls.init_options.preferences
assert(preferences.includeInlayParameterNameHints == "all")
for _, key in ipairs({
	"includeInlayFunctionParameterTypeHints",
	"includeInlayVariableTypeHints",
	"includeInlayPropertyDeclarationTypeHints",
	"includeInlayFunctionLikeReturnTypeHints",
	"includeInlayEnumMemberValueHints",
}) do
	assert(preferences[key], key .. " must be enabled for TypeScript and JavaScript")
end

local enabled = {}
vim.lsp.inlay_hint.enable = function(value, filter)
	assert(value == true)
	enabled[#enabled + 1] = filter.bufnr
end
local client
vim.lsp.get_client_by_id = function(id)
	assert(id == 42)
	return client
end
local buf = vim.api.nvim_create_buf(true, false)
local function attach(name, supported)
	client = name and {
		name = name,
		supports_method = function(_, method, bufnr)
			assert(method == "textDocument/inlayHint" and bufnr == buf)
			return supported
		end,
	} or nil
	vim.api.nvim_exec_autocmds("LspAttach", { buffer = buf, data = { client_id = 42 } })
end
for _, name in ipairs({ "rust_analyzer", "lua_ls", "ts_ls", "clangd", "kotlin_lsp", "future_server" }) do
	attach(name, true)
	assert(enabled[#enabled] == buf, name .. " must enable hints for the attached buffer")
end
assert(#enabled == 6)
attach("rust_analyzer", false)
attach("unsupported_server", false)
attach(nil)
assert(#enabled == 6, "Unsupported or missing clients must not enable hints")
print("INLAY_HINTS_OK")
