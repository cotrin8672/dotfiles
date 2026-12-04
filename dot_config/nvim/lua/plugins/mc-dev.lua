local windows = vim.fn.has("win32") == 1
local suffix = windows and ".exe" or ""

local function mcdev_navigation(bufnr, method)
	require("mcdev.navigation")[method](bufnr, nil, function(locations, err, raw_locations, encoding)
		if err then
			vim.notify(tostring(err), vim.log.levels.WARN)
		elseif not locations or #locations == 0 then
			local unresolved = raw_locations and raw_locations[1]
			vim.notify(
				unresolved and unresolved.resolutionMessage or "mcdev: no " .. method .. " found",
				vim.log.levels.INFO
			)
		elseif method == "definition" and #locations == 1 then
			vim.lsp.util.show_document(locations[1], encoding or "utf-16", { focus = true })
		else
			vim.fn.setqflist({}, " ", {
				title = "mcdev " .. method,
				items = vim.lsp.util.locations_to_items(locations, encoding or "utf-16"),
			})
			vim.cmd.copen()
		end
	end)
end

return {
	"cotrin8672/mc-dev-lsp",
	name = "mcdev-nvim",
	ft = { "java", "kotlin" },
	version = false,
	branch = "main",
	build = function(plugin)
		local rustup_cargo = vim.fs.joinpath(vim.fn.expand("~"), ".cargo", "bin", "cargo" .. suffix)
		local cargo = vim.fn.executable(rustup_cargo) == 1 and rustup_cargo or "cargo"
		local process = vim.system({
			cargo,
			"build",
			"--release",
			"--locked",
			"--bin",
			"mcdev-companion",
			"--target-dir",
			vim.fs.joinpath(plugin.dir, "target"),
		}, { cwd = plugin.dir, text = true }):wait()
		if process.code ~= 0 then
			error(process.stderr)
		end
	end,
	init = function(plugin)
		vim.opt.rtp:prepend(plugin.dir .. "/mcdev-nvim")
	end,
	opts = function(plugin)
		local installed = vim.fs.joinpath(vim.fn.stdpath("data"), "mcdev", "bin", "ktlsp" .. suffix)
		local host = vim.env.KTLSP_BIN or (vim.fn.executable(installed) == 1 and installed or "ktlsp" .. suffix)
		return {
			ktlsp = { cmd = { host } },
			companion = {
				cmd = {
					vim.env.MCDEV_COMPANION_BIN
						or vim.fs.joinpath(plugin.dir, "target", "release", "mcdev-companion" .. suffix),
				},
			},
			navigation = { enable = false },
			code_action = { enable = true },
			diagnostics = {
				enabled = true,
				events = { "TextChanged", "TextChangedI", "TextChangedP", "InsertLeave", "BufWritePost" },
				debounce_ms = 500,
				insert_mode = true,
			},
			insert = {
				at_target = "smart",
				mixin_class_import = true,
				inject_method_descriptor = "auto",
			},
		}
	end,
	config = function(_, opts)
		local mcdev = require("mcdev")
		mcdev.setup(opts)
		local function start(bufnr)
			local filetype = vim.bo[bufnr].filetype
			if filetype ~= "java" and filetype ~= "kotlin" then
				return
			end
			local root = require("config.mcdev").root(bufnr)
			if not root then
				return
			end
			if vim.fn.executable(opts.companion.cmd[1]) ~= 1 then
				vim.notify_once("mcdev: run :Lazy build mcdev-nvim to build the Rust companion", vim.log.levels.ERROR)
				return
			end
			local capabilities = vim.lsp.protocol.make_client_capabilities()
			-- Blink loads mcdev as a dependency, so loading Blink is deferred until after setup.
			if type(package.loaded["blink.cmp"]) == "table" then
				capabilities = require("blink.cmp").get_lsp_capabilities(capabilities)
			end
			vim.api.nvim_buf_call(bufnr, function()
				mcdev.ktlsp.start_or_attach({
					root_dir = root,
					capabilities = capabilities,
					on_attach = function(_, attached)
						mcdev.attach.setup(attached)
						for key, method in pairs({ ["<leader>md"] = "definition", ["<leader>mr"] = "references" }) do
							vim.keymap.set("n", key, function()
								mcdev_navigation(attached, method)
							end, { buffer = attached, desc = "MC " .. method })
						end
						vim.keymap.set("n", "<leader>mh", function()
							mcdev.hover.show(attached)
						end, { buffer = attached, desc = "MC hover" })
					end,
				})
			end)
		end
		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("McdevKtlspAttach", { clear = true }),
			pattern = { "java", "kotlin" },
			callback = function(event)
				start(event.buf)
			end,
		})
		start(vim.api.nvim_get_current_buf())
	end,
}
