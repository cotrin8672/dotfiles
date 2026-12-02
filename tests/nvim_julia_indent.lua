-- Real config required: XDG_CONFIG_HOME=~/.config nvim --headless -c "luafile tests/nvim_julia_indent.lua"
local cases = {
	-- `end` inside an index must not close the for block.
	{ "    for parameter in call.args[2:end]", "        x" },
	-- A comprehension `for` must not open a block.
	{ "    names = [first(splitarg(arg)) for arg in [parts[:args]; parts[:keywords]]]", "    x" },
}
local index = 0
local function run()
	index = index + 1
	local case = cases[index]
	if not case then
		print("JULIA_INDENT_OK")
		return vim.cmd("qa!")
	end
	local path = vim.fn.tempname() .. ".jl"
	vim.fn.writefile({ "function f(call)", case[1], "end" }, path)
	vim.cmd("edit " .. path)
	vim.defer_fn(function()
		local ok, err = pcall(function()
			assert(vim.b.current_syntax == "julia", "regex syntax not loaded")
			vim.api.nvim_win_set_cursor(0, { 2, 0 })
			vim.api.nvim_feedkeys(vim.keycode("ox<Esc>"), "tx", false)
			local got = vim.fn.getline(3)
			assert(got == case[2], ("case %d: got [%s]"):format(index, got))
		end)
		vim.fn.delete(path)
		if not ok then
			print(err)
			return vim.cmd("cquit 1")
		end
		vim.cmd("bwipeout!")
		run()
	end, 1500)
end
run()
