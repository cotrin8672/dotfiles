-- Runs retex --watch for the nearest main.tex and reports build errors as diagnostics.
local M = {}

local ns = vim.api.nvim_create_namespace("retex")
local watches = {} -- root -> { job, bufs, stopping }

-- Returns a stream handler that calls on_build(items, summary) after each build.
function M.reporter(on_build)
	local partial, pending = "", {}
	return function(_, data)
		if not data then
			return
		end
		local lines = vim.split(partial .. data, "\n", { plain = true })
		partial = table.remove(lines)
		for _, line in ipairs(lines) do
			local file, lnum, col, severity, message = line:match("^(.-):(%d+):(%d+): (%a+): (.*)$")
			if file then
				table.insert(pending, {
					file = file,
					lnum = tonumber(lnum) - 1,
					col = tonumber(col) - 1,
					severity = severity == "error" and vim.diagnostic.severity.ERROR or vim.diagnostic.severity.WARN,
					message = message,
				})
			elseif line:match("^retex: wrote") or line:match("^retex: no PDF") then
				on_build(pending, line)
				pending = {}
			end
		end
	end
end

local function publish(root, state, items, summary)
	for buf in pairs(state.bufs) do
		if vim.api.nvim_buf_is_valid(buf) then
			vim.diagnostic.reset(ns, buf)
		end
	end
	state.bufs = {}
	local by_buf = {}
	for _, item in ipairs(items) do
		local path = item.file:sub(1, 1) == "/" and item.file or vim.fs.joinpath(root, item.file)
		local buf = vim.fn.bufadd(path)
		by_buf[buf] = by_buf[buf] or {}
		item.source = "retex"
		table.insert(by_buf[buf], item)
	end
	for buf, diagnostics in pairs(by_buf) do
		vim.diagnostic.set(ns, buf, diagnostics)
		state.bufs[buf] = true
	end
	if summary:match("^retex: no PDF") then
		vim.notify(summary, vim.log.levels.ERROR, { title = "retex" })
	end
end

-- shortcut: one watcher per Neovim; a second Neovim on the same project starts another, add a lock file if that happens.
function M.attach()
	if vim.g.tex_watch == false or vim.fn.executable("retex") == 0 then
		return
	end
	local root = vim.fs.root(0, "main.tex")
	if not root or watches[root] then
		return
	end
	local state = { bufs = {} }
	watches[root] = state
	local on_stderr = M.reporter(function(items, summary)
		vim.schedule(function()
			publish(root, state, items, summary)
		end)
	end)
	state.job = vim.system(
		{ "retex", "--watch", "--no-clear", "-q", "--message-format=short", "-synctex=1", "main.tex" },
		{ cwd = root, stdout = false, stderr = on_stderr },
		function(res)
			vim.schedule(function()
				watches[root] = nil
				if not state.stopping then
					vim.notify(("retex --watch exited (%d)"):format(res.code), vim.log.levels.WARN, { title = "retex" })
				end
			end)
		end
	)
end

vim.api.nvim_create_autocmd("VimLeavePre", {
	group = vim.api.nvim_create_augroup("TexWatch", { clear = true }),
	callback = function()
		for _, state in pairs(watches) do
			state.stopping = true
			state.job:kill("sigterm")
		end
	end,
})

return M
