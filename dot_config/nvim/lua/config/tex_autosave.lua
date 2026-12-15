local M = {}

local function can_save(buf)
	if not vim.api.nvim_buf_is_loaded(buf) or vim.b[buf].tex_autosave == false then
		return false
	end
	local options = vim.bo[buf]
	return (options.filetype == "tex" or options.filetype == "plaintex")
		and options.buftype == ""
		and options.modifiable
		and not options.readonly
		and options.modified
		and vim.api.nvim_buf_get_name(buf) ~= ""
end

function M.attach()
	local buf = vim.api.nvim_get_current_buf()
	local group = vim.api.nvim_create_augroup("TexAutosave", { clear = false })
	vim.api.nvim_clear_autocmds({ group = group, buffer = buf })
	vim.api.nvim_create_autocmd("ModeChanged", {
		group = group,
		buffer = buf,
		desc = "Save TeX after leaving Insert or Replace mode",
		callback = function()
			local event = vim.v.event
			if event.new_mode ~= "n" or not event.old_mode:match("^[iR]") or not can_save(buf) then
				return
			end
			vim.schedule(function()
				if not can_save(buf) or vim.api.nvim_get_current_buf() ~= buf or vim.api.nvim_get_mode().mode ~= "n" then
					return
				end
				local ok, err = pcall(vim.cmd, "silent update")
				if not ok then
					vim.notify(tostring(err), vim.log.levels.ERROR, { title = "TeX autosave" })
				end
			end)
		end,
	})
end

return M
