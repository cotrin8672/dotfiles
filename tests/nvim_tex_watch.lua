-- nvim --headless -u NONE -i NONE -l tests/nvim_tex_watch.lua
vim.opt.runtimepath:prepend("dot_config/nvim")
local watch = require("config.tex_watch")

-- Parser: messages split across chunks, one report per build.
local builds = {}
local feed = watch.reporter(function(items, summary)
	table.insert(builds, { items = items, summary = summary })
end)
feed(nil, "-- 18:25:07 building main.tex ---\nsections/a.tex:3:4: err")
feed(nil, "or: undefined command \\foo\nretex: no PDF written with 1 errors\n")
feed(nil, "retex: wrote main.pdf (3 pages)\n")
assert(#builds == 2, vim.inspect(builds))
local item = builds[1].items[1]
assert(item.file == "sections/a.tex" and item.lnum == 2 and item.col == 3, vim.inspect(item))
assert(item.message == "undefined command \\foo")
assert(#builds[2].items == 0)

-- End to end: retex reports the error as a diagnostic.
if vim.fn.executable("retex") == 1 then
	local dir = vim.fn.tempname()
	vim.fn.mkdir(dir)
	vim.fn.writefile({ "\\documentclass{article}", "\\begin{document}", "hi \\undefinedcmd", "\\end{document}" }, dir .. "/main.tex")
	vim.cmd.edit(dir .. "/main.tex")
	watch.attach()
	assert(vim.wait(30000, function()
		return #vim.diagnostic.get(0) > 0
	end), "no retex diagnostics")
	assert(vim.diagnostic.get(0)[1].lnum == 2)
	vim.api.nvim_exec_autocmds("VimLeavePre", {})
end
print("ok")
