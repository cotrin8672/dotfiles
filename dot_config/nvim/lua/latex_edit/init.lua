local M = {}
local add_indent
local deleting_surround = false
local original_add

local queries = {
	environment = [[
		(_ begin: (begin)) @owner
	]],
	command = [[
		[
			(generic_command)
			(section)
			(subsection)
			(subsubsection)
			(paragraph)
			(subparagraph)
			(chapter)
			(part)
		] @owner
		[
			(subscript (command_name) @script_command)
			(superscript (command_name) @script_command)
		]
	]],
}

local math_fonts = {
	["\\mathrm"] = true,
	["\\mathbf"] = true,
	["\\mathit"] = true,
	["\\mathsf"] = true,
	["\\mathtt"] = true,
	["\\mathnormal"] = true,
	["\\mathbb"] = true,
	["\\mathcal"] = true,
	["\\mathfrak"] = true,
	["\\mathscr"] = true,
}

local function region(start_row, start_col, end_row, end_col)
	local result = { from = { line = start_row + 1, col = start_col + 1 } }
	if start_row ~= end_row or start_col ~= end_col then
		result.to = { line = end_row + 1, col = end_col }
	end
	return result
end

local function environment_pair(owner, buf)
	if owner:has_error() then
		return
	end
	local open, close = owner:field("begin")[1], owner:field("end")[1]
	if not close then
		return
	end
	local open_name, close_name = open:field("name")[1], close:field("name")[1]
	if open:has_error() or close:has_error() or not open_name or not close_name then
		return
	end
	if vim.treesitter.get_node_text(open_name, buf) ~= vim.treesitter.get_node_text(close_name, buf) then
		return
	end
	-- The parser represents additional environment arguments as body nodes.
	-- Refuse to edit if we cannot tell a leading argument from grouped body text.
	local next_node = open:next_named_sibling()
	while next_node and next_node:type() == "line_comment" do
		next_node = next_node:next_named_sibling()
	end
	if next_node and (next_node:type() == "curly_group" or next_node:type() == "brack_group") then
		return
	end
	return { left = region(open:range()), right = region(close:range()) }
end

local function command_pair(candidate)
	local owner = candidate.node
	local command, argument
	if candidate.script then
		command, argument = owner, candidate.argument
	else
		local arguments = owner:field("arg")
		command, argument = owner:field("command")[1], arguments[1]
		if owner:has_error() or not command or #arguments ~= 1 or argument:type() ~= "curly_group" then
			return
		end
	end
	local start_row, start_col = command:start()
	local arg_row, arg_col = argument:start()
	local end_row, end_col = argument:end_()
	if candidate.script and deleting_surround then
		local literal = vim.treesitter.get_node_text(argument, 0):match("^%{%s*([%w])%s*%}$")
		local content = argument:named_child(0)
		if literal and content and vim.treesitter.get_node_text(content, 0) == literal then
			local first_row, first_col = content:start()
			local last_row, last_col = content:end_()
			return {
				left = region(start_row, start_col, first_row, first_col),
				right = region(last_row, last_col, end_row, end_col),
			}
		end
		-- Keep the argument grouped so _{ext} does not become _ext.
		return {
			left = region(start_row, start_col, arg_row, arg_col),
			right = region(end_row, end_col, end_row, end_col),
		}
	end
	return {
		left = region(start_row, start_col, arg_row, arg_col + 1),
		right = region(end_row, end_col - 1, end_row, end_col),
	}
end

local function script_candidate(command, buf)
	-- The LaTeX grammar puts _\mathrm and its argument in separate nodes.
	local script = command:parent()
	local text = script:parent()
	if not text or text:type() ~= "text" or script:next_named_sibling() then
		return
	end
	local argument = text:next_named_sibling()
	if not argument or argument:type() ~= "curly_group" or argument:has_error() then
		return
	end
	local command_row, command_col = command:end_()
	local arg_row, arg_col = argument:start()
	if command_row ~= arg_row or command_col ~= arg_col or not math_fonts[vim.treesitter.get_node_text(command, buf)] then
		return
	end
	return { node = command, argument = argument, script = true }
end

local function before_or_equal(a, b)
	return a.line < b.line or (a.line == b.line and a.col <= b.col)
end

local function line_text(line)
	return vim.api.nvim_buf_get_lines(0, line - 1, line, false)[1]
end

local function owner_region(kind, owner)
	local start_row, start_col, end_row, end_col = owner:range()
	if kind == "command" and owner:type() == "generic_command" and #owner:field("arg") == 0 then
		-- Include a nearby option as a blocker even if the parser left it
		-- outside the command node.
		local _, option_end = line_text(end_row + 1):sub(end_col + 1):find("^%s*%b[]")
		end_col = end_col + (option_end or 0)
	end
	return region(start_row, start_col, end_row, end_col)
end

local function inside_unowned_group(root, owner, argument, pos)
	local row, col = pos.line - 1, pos.col - 1
	local node = root:named_descendant_for_range(row, col, row, col + 1)
	local found_group = false
	while node do
		if node:id() == owner:id() then
			return found_group
		end
		if not found_group and (node:type() == "curly_group" or node:type() == "curly_group_text") then
			if argument and node:id() == argument:id() then
				return false
			end
			found_group = true
		end
		node = node:parent()
	end
	return false
end

local function covering(kind, reference)
	local buf = vim.api.nvim_get_current_buf()
	local parser = vim.treesitter.get_parser(buf, "latex", { error = false })
	local tree = parser and parser:parse()[1]
	if not tree then
		return {}
	end

	local root = tree:root()
	local query = vim.treesitter.query.parse("latex", queries[kind])
	local owners = {}
	for id, node in query:iter_captures(root, buf) do
		local candidate = { node = node }
		if query.captures[id] == "script_command" then
			candidate = script_candidate(node, buf)
		end
		if candidate then
			local span = owner_region(kind, node)
			if candidate.script then
				local start_row, start_col = node:start()
				local end_row, end_col = candidate.argument:end_()
				span = region(start_row, start_col, end_row, end_col)
			end
			if span.to
				and before_or_equal(span.from, reference.from)
				and before_or_equal(reference.to or reference.from, span.to)
			then
				-- Tree-sitter visits parents before their children.
				table.insert(owners, 1, candidate)
			end
		end
	end
	-- An optional argument can make the parser leave later groups unattached.
	-- Do not use the parent command when the nearest group is not its argument.
	local nearest = owners[1]
	if kind == "command" and nearest then
		local boundary = nearest.script and nearest.argument:parent() or nearest.node
		local argument = nearest.argument or nearest.node:field("arg")[1]
		if inside_unowned_group(root, boundary, argument, reference.from) then
			return {}
		end
	end
	return owners
end

local function get_pair(kind, owner)
	if kind == "environment" then
		return environment_pair(owner.node, vim.api.nvim_get_current_buf())
	end
	return command_pair(owner)
end

local function surround_input(kind)
	return function()
		local pos = vim.api.nvim_win_get_cursor(0)
		local owners = covering(kind, { from = { line = pos[1], col = pos[2] + 1 } })
		local results = {}
		for _, owner in ipairs(owners) do
			local pair = get_pair(kind, owner)
			if not pair then
				break
			end
			table.insert(results, pair)
		end
		return results
	end
end

local function on_own_line(part)
	return not line_text(part.from.line):sub(1, part.from.col - 1):find("%S")
		and not line_text(part.to.line):sub(part.to.col + 1):find("%S")
end

local function textobject(kind)
	return function(ai_type, _, opts)
		local owners = covering(kind, opts.reference_region)
		local pair
		for i = 1, opts.n_times do
			pair = owners[i] and get_pair(kind, owners[i])
			if not pair then
				return
			end
		end

		local left, right = pair.left, pair.right
		if kind == "environment" and left.to.line < right.from.line and on_own_line(left) and on_own_line(right) then
			local first = ai_type == "a" and left.from.line or left.to.line + 1
			local last = ai_type == "a" and right.to.line or right.from.line - 1
			if first <= last then
				return {
					from = { line = first, col = 1 },
					to = { line = last, col = math.max(#line_text(last), 1) },
					vis_mode = "V",
				}
			end
			return
		end
		if ai_type == "a" then
			return { from = left.from, to = right.to, vis_mode = "v" }
		end
		local inner = region(left.to.line - 1, left.to.col, right.from.line - 1, right.from.col - 1)
		if inner.to then
			inner.vis_mode = "v"
			return inner
		end
	end
end

local function environment_output()
	local input = require("mini.surround").user_input("LaTeX environment")
	local name, options = vim.trim(input or ""):match("^([%w@_-]+%*?)(.*)$")
	if not name then
		return
	end
	options = vim.trim(options)
	if options ~= "" and not options:match("^%b[]$") then
		return
	end
	local line_break = add_indent and ("\n" .. add_indent) or ""
	return {
		left = "\\begin{" .. name .. "}" .. options .. line_break,
		right = line_break .. "\\end{" .. name .. "}",
	}
end

local function command_output()
	local input = require("mini.surround").user_input("LaTeX command")
	local name = vim.trim(input or ""):match("^\\?([%a@]+%*?)$")
	if name then
		return { left = "\\" .. name .. "{", right = "}" }
	end
end

function M.setup_surround(surround)
	if original_add then
		return
	end
	-- Add and Replace share an output callback. Preserve the current layout on Replace.
	original_add = surround.add
	local original_delete = surround.delete
	surround.delete = function(...)
		local previous = deleting_surround
		deleting_surround = true
		local ok, result = pcall(original_delete, ...)
		deleting_surround = previous
		if not ok then
			error(result, 0)
		end
		return result
	end
	surround.add = function(mode, ...)
		local mark = vim.api.nvim_buf_get_mark(0, mode == "visual" and "<" or "[")
		local line = line_text(mark[1] > 0 and mark[1] or vim.fn.line("."))
		local indent = line:match("^%s*")
		local linewise = mode == "line" or (mode == "visual" and vim.fn.visualmode() == "V")
		local previous = add_indent
		add_indent = linewise and indent or indent:sub(1, mark[2])
		local ok, result = pcall(original_add, mode, ...)
		add_indent = previous
		if not ok then
			error(result, 0)
		end
		return result
	end
end

function M.attach()
	if vim.b.latex_edit_previous_config then
		return
	end
	vim.b.latex_edit_previous_config = {
		surround = vim.b.minisurround_config,
		ai = vim.b.miniai_config,
	}
	local undo = vim.b.undo_ftplugin
	vim.b.undo_ftplugin = (undo and (undo .. " | ") or "") .. "lua require('latex_edit').detach()"
	vim.b.minisurround_config = vim.tbl_deep_extend("force", vim.b.minisurround_config or {}, {
		n_lines = 10000,
		-- MiniSurround's linewise deletion also dedents the body.
		respect_selection_type = false,
		custom_surroundings = {
			e = { input = surround_input("environment"), output = environment_output },
			f = { input = surround_input("command"), output = command_output },
		},
	})
	vim.b.miniai_config = vim.tbl_deep_extend("force", vim.b.miniai_config or {}, {
		n_lines = 10000,
		custom_textobjects = { e = textobject("environment"), f = textobject("command") },
	})
end

function M.detach()
	local previous = vim.b.latex_edit_previous_config
	if previous then
		vim.b.minisurround_config = previous.surround
		vim.b.miniai_config = previous.ai
		vim.b.latex_edit_previous_config = nil
	end
end

return M
