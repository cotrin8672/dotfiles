local M = {}

local defaults = {
	command = "zenhan.exe",
	off_arg = "0",
	on_arg = "1",
}

local available = nil
local running = false
local pending_arg = nil

local function is_available(command)
	if available == nil then
		available = vim.fn.executable(command) == 1
		if not available then
			vim.notify_once("zenhan.exe not found", vim.log.levels.ERROR)
		end
	end

	return available
end

local function run(opts, arg)
	if not is_available(opts.command) then
		return
	end

	if running then
		pending_arg = arg
		return
	end

	running = true
	local ok, err = pcall(function()
		vim.system({ opts.command, arg }, {
			stdout = false,
			stderr = false,
		}, function()
			running = false

			if pending_arg then
				local next_arg = pending_arg
				pending_arg = nil
				vim.schedule(function()
					run(opts, next_arg)
				end)
			end
		end)
	end)

	if not ok then
		running = false
		vim.notify_once(("failed to start zenhan.exe: %s"):format(err), vim.log.levels.ERROR)
	end
end

-- Any non-ASCII character (Japanese, etc.) counts as full-width; ASCII as half-width.
-- Blank neighbors are skipped so `i` in the indent of a Japanese line stays full-width.
function M.is_full_width(line, col)
	local before, after = line:sub(1, col - 1), line:sub(col)
	local function near(s, from_end)
		while s ~= "" do
			local byte
			if from_end then
				byte = s:byte(-1)
				s = s:sub(1, -2)
			else
				byte = s:byte(1)
				s = s:sub(2)
			end
			if byte >= 0x80 then
				return true -- continuation/first byte of a multibyte char
			end
			if byte > 0x20 then
				return false
			end
		end
		return false
	end
	return near(before, true) or near(after, false)
end

local function mode_for_cursor()
	local cursor = vim.api.nvim_win_get_cursor(0)
	return M.is_full_width(vim.api.nvim_get_current_line(), cursor[2] + 1) and "on" or "off"
end

function M.setup(opts)
	opts = vim.tbl_deep_extend("force", defaults, opts or {})

	local group = vim.api.nvim_create_augroup("zenhan", {
		clear = true,
	})

	local function off()
		run(opts, opts.off_arg)
	end

	vim.api.nvim_create_autocmd({
		"InsertLeave",
		"CmdlineEnter",
		"CmdwinEnter",
		"FocusGained",
	}, {
		group = group,
		callback = off,
	})

	vim.api.nvim_create_autocmd("InsertEnter", {
		group = group,
		callback = function()
			run(opts, mode_for_cursor() == "on" and opts.on_arg or opts.off_arg)
		end,
	})
end

return M
