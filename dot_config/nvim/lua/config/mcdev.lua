local M = {}

local build_files = { "build.gradle", "build.gradle.kts" }
local project_markers = { { ".mcdev", "settings.gradle", "settings.gradle.kts", "gradlew", "gradlew.bat" }, build_files }
local mod_files = {
	".mcdev",
	"src/main/resources/fabric.mod.json",
	"src/main/resources/quilt.mod.json",
	"src/main/resources/META-INF/neoforge.mods.toml",
	"src/main/resources/META-INF/mods.toml",
}
local mod_plugins = { "fabric-loom", "architectury-loom", "net.minecraftforge.gradle", "net.neoforged" }

local function is_mod(dir)
	for _, name in ipairs(mod_files) do
		if vim.fn.filereadable(vim.fs.joinpath(dir, name)) == 1 then
			return true
		end
	end
	for _, name in ipairs({ "build.gradle", "build.gradle.kts", "gradle/libs.versions.toml" }) do
		local path = vim.fs.joinpath(dir, name)
		if vim.fn.filereadable(path) == 1 then
			for _, line in ipairs(vim.fn.readfile(path)) do
				for _, id in ipairs(mod_plugins) do
					if line:find(id, 1, true) then
						return true
					end
				end
			end
		end
	end
	return false
end

function M.root(bufnr)
	if vim.bo[bufnr].buftype ~= "" or vim.api.nvim_buf_get_name(bufnr) == "" then
		return nil
	end
	local root = vim.fs.root(bufnr, project_markers)
	if not root then
		return nil
	end
	local module = vim.fs.root(bufnr, build_files)
	if is_mod(root) or (module and module ~= root and is_mod(module)) then
		return vim.fs.normalize(vim.uv.fs_realpath(root) or root)
	end
end

return M
