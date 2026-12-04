-- mise exec -- nvim --headless --clean -i NONE -n -l tests/nvim_julia_format_lint.lua
local root = vim.fn.fnamemodify("dot_config/nvim", ":p"):gsub("[/\\]$", "")
vim.opt.rtp:prepend(root)
for _, plugin in ipairs({ "conform.nvim", "nvim-lint" }) do
	vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/" .. plugin)
end
local conform = require("conform")
conform.setup(require("plugins.conform").opts)
require("plugins.nvim-lint").config()
local lint = require("lint")
local path = vim.fn.tempname() .. ".jl"
local ok, err = pcall(function()
	vim.cmd("edit " .. vim.fn.fnameescape(path))
	vim.bo.filetype = "julia"
	local buf = vim.api.nvim_get_current_buf()
	assert(conform.get_formatter_info("runic", buf).available, "Runic executable unavailable")
	assert(conform.list_formatters(buf)[1].name == "runic", "Julia formatter must be Runic")
	assert(lint.linters_by_ft.julia == nil, "Julia diagnostics should come from JETLS, not nvim-lint")
	local writes = 0
	vim.api.nvim_create_autocmd("BufWritePost", {
		buffer = buf,
		callback = function()
			writes = writes + 1
			assert(vim.fn.readfile(path)[1] == "x = 1 + 2", "First write must already contain formatted Julia")
		end,
	})
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "x=1+2" })
	vim.cmd("wall")
	assert(not vim.bo[buf].modified and vim.fn.readfile(path)[1] == "x = 1 + 2")

	assert(writes == 1, "Julia must not write again after formatting")
end)
vim.cmd("silent! bwipeout!")
vim.fn.delete(path)
assert(ok, err)
print("JULIA_RUNIC_FORMAT_OK")
