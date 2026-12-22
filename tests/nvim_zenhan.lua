-- Run from the repository root: nvim --headless -u NONE -i NONE -l tests/nvim_zenhan.lua
vim.opt.rtp:prepend("dot_config/nvim")
local zenhan = require("config.zenhan")

local function fullwidth(line, col)
	local actual = zenhan.is_full_width(line, col)
	assert(actual == true, ("expected full-width at %d of %q"):format(col, line))
end

local function halfwidth(line, col)
	local actual = zenhan.is_full_width(line, col)
	assert(actual == false, ("expected half-width at %d of %q"):format(col, line))
end

fullwidth("日本語", 10)
fullwidth("日本語", 4)
fullwidth("abc 日本語", 10)
halfwidth("abc def", 4)
fullwidth("abc 日本語", 4)
halfwidth("", 1)
fullwidth("  日本語", 3) -- blank neighbors skipped
halfwidth("abc 日本語", 1)

print("zenhan checks passed")
