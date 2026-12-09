return function(sm)
	local submode_color = "#7DAEA3"
	local smart_splits = vim.fn.exists(":SmartResizeLeft") == 2

	local window_sm = sm.build_submode({
		name = "WINDOW",
		display_name = "WINDOW",
		color = submode_color,
		timeoutlen = vim.o.timeoutlen,
	}, {
		{ "h", smart_splits and "<Cmd>SmartResizeLeft<CR>" or "<Cmd>vertical resize -1<CR>" },
		{ "j", smart_splits and "<Cmd>SmartResizeDown<CR>" or "<Cmd>resize +1<CR>" },
		{ "k", smart_splits and "<Cmd>SmartResizeUp<CR>" or "<Cmd>resize -1<CR>" },
		{ "l", smart_splits and "<Cmd>SmartResizeRight<CR>" or "<Cmd>vertical resize +1<CR>" },
		{ "<M-h>", smart_splits and "<Cmd>SmartCursorMoveLeft<CR>" or "<Cmd>wincmd h<CR>" },
		{ "<M-j>", smart_splits and "<Cmd>SmartCursorMoveDown<CR>" or "<Cmd>wincmd j<CR>" },
		{ "<M-k>", smart_splits and "<Cmd>SmartCursorMoveUp<CR>" or "<Cmd>wincmd k<CR>" },
		{ "<M-l>", smart_splits and "<Cmd>SmartCursorMoveRight<CR>" or "<Cmd>wincmd l<CR>" },
		{ "s", "<Cmd>split<CR>" },
		{ "v", "<Cmd>vsplit<CR>" },
		{ "x", "<Cmd>close<CR>" },
		{
			"<Esc>",
			function()
				return "", sm.EXIT_SUBMODE
			end,
		},
	})

	vim.keymap.set("n", "<leader>w", function()
		sm.enable(window_sm)
	end, { desc = "Window submode" })
end
