-- nvim --headless -u NONE -i NONE -l tests/nvim_julia_arguments.lua
vim.opt.rtp:prepend("dot_config/nvim")
for _, plugin in ipairs({ "mini.ai", "mini.extra" }) do
	vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/" .. plugin)
end
local ai = require("mini.ai")
ai.setup(require("plugins.mini-ai").opts())

local function buffer(text, cursor, filetype)
	vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(true, false))
	vim.bo.filetype = filetype or "julia"
	vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(text, "\n", { plain = true }))
	local start = assert(text:find(cursor, 1, true))
	local prefix = text:sub(1, start - 1)
	local _, row = prefix:gsub("\n", "")
	vim.api.nvim_win_set_cursor(0, { row + 1, #(prefix:match("[^\n]*$")) })
end

local function selection(kind)
	local region = assert(ai.find_textobject(kind, "a"))
	local lines = vim.api.nvim_buf_get_text(
		0, region.from.line - 1, region.from.col - 1, region.to.line - 1, region.to.col, {}
	)
	return table.concat(lines, "\n")
end

for _, text in ipairs({
	"f(x; kw=1, other=2)",
	"f(first, x; kw=1, other=2)",
	"f(\n    x;\n    kw=1,\n    other=2,\n)",
	"function f(x; kw=1, other=2)\nend",
}) do
	buffer(text, "x")
	assert(selection("i") == "x", selection("i"))
	assert(not selection("a"):find("kw", 1, true), selection("a"))
	vim.api.nvim_feedkeys(vim.keycode("vaad"), "mx", false)
	local remaining = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
	assert(remaining:find("kw=1", 1, true), remaining)
	assert(remaining:find("other=2", 1, true), remaining)
end

for _, argument in ipairs({ "nested(a; b=1)", '"a;b,c"', "[1; 2]", "kw=nested(a; b=1)" }) do
	buffer("f(" .. argument .. "; other=2)", argument)
	assert(selection("i") == argument, selection("i"))
	assert(not selection("a"):find("other", 1, true), selection("a"))
end

buffer("f(x; kw=1, other=2)", "kw=1")
assert(selection("i") == "kw=1", selection("i"))
buffer("f(x; kw=1, other=2)", "other=2")
assert(selection("i") == "other=2", selection("i"))

-- Switching filetypes must restore the original comma-only behavior.
buffer("f(x; kw=1, other=2)", "x", "lua")
assert(selection("i") == "x; kw=1", selection("i"))
buffer("f(x, other)", "x", "lua")
assert(selection("i") == "x", selection("i"))
print("JULIA_ARGUMENTS_OK")
