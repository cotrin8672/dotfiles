-- nvim --headless -u NONE -i NONE -l tests/nvim_latex_edit.lua
vim.opt.runtimepath:prepend("dot_config/nvim")
vim.opt.runtimepath:append("dot_config/nvim/after")
for _, plugin in ipairs({ "mini.ai", "mini.extra", "mini.surround" }) do
	vim.opt.runtimepath:append(vim.fn.stdpath("data") .. "/lazy/" .. plugin)
end
vim.opt.runtimepath:append(vim.fn.stdpath("data") .. "/site")

local ai = require("mini.ai")
local surround = require("mini.surround")
ai.setup(require("plugins.mini-ai").opts())
local surround_spec = require("plugins.mini-surround")
surround_spec.config(nil, surround_spec.opts)
vim.cmd.filetype("plugin on")
vim.opt.shiftwidth = 2
vim.opt.expandtab = true

local input
surround.user_input = function()
	return input
end

local function buffer(text, cursor, filetype)
	vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(true, false))
	vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(text, "\n", { plain = true }))
	vim.bo.filetype = filetype or "tex"
	local first = assert(text:find(cursor, 1, true))
	local prefix = text:sub(1, first - 1)
	local _, row = prefix:gsub("\n", "")
	vim.api.nvim_win_set_cursor(0, { row + 1, #(prefix:match("[^\n]*$")) })
end

local function keys(sequence)
	vim.api.nvim_feedkeys(vim.keycode(sequence), "mx", false)
end

local function expect(text)
	local actual = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
	assert(actual == text, ("expected:\n%s\nactual:\n%s"):format(text, actual))
end

buffer("word", "word")
input = "equation*"
keys("saiwe")
expect("\\begin{equation*}\nword\n\\end{equation*}")
input = "aligned"
keys("sree")
expect("\\begin{aligned}\nword\n\\end{aligned}")
keys("sde")
expect("\nword\n")

buffer("  ここに要旨を書く。", "ここ")
input = "abstract"
keys("Vsae")
expect("  \\begin{abstract}\n  ここに要旨を書く。\n  \\end{abstract}")

buffer("word", "word")
input = "figure [htbp]"
keys("Vsae")
expect("\\begin{figure}[htbp]\nword\n\\end{figure}")
keys("sde")
expect("\nword\n")

local nested = [[
\begin{figure}[htbp]
  \begin{figure}[t]
    本文
    % \end{figure}
  \end{figure}
\end{figure}]]
buffer(nested, "本文")
keys("viey")
assert(vim.fn.getreg('"') == "    本文\n    % \\end{figure}\n")
keys("vaey")
assert(vim.fn.getreg('"') == "  \\begin{figure}[t]\n    本文\n    % \\end{figure}\n  \\end{figure}\n")
vim.api.nvim_win_set_cursor(0, { 3, 4 })
keys("sde")
expect("\\begin{figure}[htbp]\n  \n    本文\n    % \\end{figure}\n  \n\\end{figure}")

local empty_nested = [[
\begin{outer}
  \begin{inner}
  \end{inner}
  keep
\end{outer}]]
buffer(empty_nested, [[\end{inner}]])
keys("die")
expect(empty_nested)

local tabular = [[
\begin{center}
  \begin{tabular}[t]{cc}
    1 & 2
  \end{tabular}
\end{center}]]
buffer(tabular, "1 & 2")
keys("sde")
expect(tabular)
keys("die")
expect(tabular)
input = "center"
keys("sree")
expect(tabular)

local commented_argument = [[
\begin{tabular}% column spec follows
  {cc}
  1 & 2
\end{tabular}]]
buffer(commented_argument, "1 & 2")
keys("sde")
expect(commented_argument)

buffer("\\begin{verbatim}\n      spaces\n\\end{verbatim}", "spaces")
keys("sde")
expect("\n      spaces\n")

buffer([[left \begin{center}中\end{center} right]], "中")
keys("die")
expect([[left \begin{center}\end{center} right]])
keys("dae")
expect("left  right")

buffer([[\begin{verbatim}\begin{fake}\end{verbatim}]], "fake")
assert(ai.find_textobject("a", "e").from.col == 1)

buffer([[\begin{figure}word\end{center}]], "word")
keys("sde")
expect([[\begin{figure}word\end{center}]])

local incomplete = [[
\begin{center}
  \begin{broken}word
\end{center}]]
buffer(incomplete, "word")
keys("die")
expect(incomplete)
keys("sde")
expect(incomplete)

buffer("word", "word", "plaintex")
input = [[\textbf]]
keys("saiwf")
expect([[\textbf{word}]])
input = "emph"
keys("srff")
expect([[\emph{word}]])
keys("sdf")
expect("word")
input = nil
keys("saiwe")
expect("word")

buffer([[\textbf{outside \emph{中}}]], "中")
keys("vify")
assert(vim.fn.getreg('"') == "中")
keys("sdf")
expect([[\textbf{outside 中}]])

buffer([[\frac{1}{2}]], "1")
keys("sdf")
expect([[\frac{1}{2}]])

local nested_command = [[\textbf{\frac{a}{b}}]]
buffer(nested_command, "b}}")
keys("dif")
expect(nested_command)
keys("sdf")
expect(nested_command)
keys("2sdf")
expect(nested_command)

buffer([[\textbf{\emph{}}]], "}}")
keys("dif")
expect([[\textbf{\emph{}}]])

local optional_command = [[\textbf{\emph[opt]{Title} Keep}]]
buffer(optional_command, "Title")
keys("dif")
expect(optional_command)
keys("sdf")
expect(optional_command)
buffer(optional_command, "opt")
keys("dif")
expect(optional_command)

buffer([[$\mathrm{m}$]], "m}$")
keys("sdf")
expect("$m$")

buffer([[$E_\mathrm{m}(z,T)$]], "m}(")
keys("sdf")
expect("$E_m(z,T)$")

buffer("$E^\\mathrm{\n m\n}$", "m\n")
keys("sdf")
expect("$E^m$")

buffer([[$E_\mathrm{ext}(z,T)$]], "ext")
keys("sdf")
expect([[$E_{ext}(z,T)$]])

buffer([[$E^\mathrm{ABC}+1$]], "mathrm")
keys("sdf")
expect([[$E^{ABC}+1$]])

buffer([[$\sqrt{1-\kappa_\mathrm{ext}}$]], "ext")
input = "mathbf"
keys("srff")
expect([[$\sqrt{1-\kappa_\mathbf{ext}}$]])

buffer([[$E_\mathrm{m}$]], "m}$")
keys("vify")
assert(vim.fn.getreg('"') == "m")

buffer([[$E_\frac{1}{2}$]], "1")
keys("sdf")
expect([[$E_\frac{1}{2}$]])

buffer([[\begin{outer}\begin{inner}body\end{inner}\end{outer}]], "body")
keys("2sde")
expect([[\begin{inner}body\end{inner}]])

buffer([[\begin{center}word\end{center} outside]], "outside")
keys("die")
expect([[\begin{center}word\end{center} outside]])
keys("sde")
expect([[\begin{center}word\end{center} outside]])

buffer("call(word)", "word")
vim.bo.filetype = "lua"
assert(vim.b.minisurround_config == nil and vim.b.miniai_config == nil)
keys("sdf")
expect("word")

print("LATEX_EDIT_OK")
