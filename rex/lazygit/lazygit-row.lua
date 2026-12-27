-- The row of a file in lazygit's Files panel while the panel is filtered by
-- that file's path. Used by rex/lazygit/lazygit-select.sh:
--
--   nvim -u NONE -l lazygit-row.lua <path from the repo root>
--
-- Prints "<row> <total rows>", counted as lazygit's footer does ("N of M":
-- folders count, section titles don't). Exits 1 if the file isn't listed.
--
-- The filter also matches other paths that contain the same text (init.lua
-- finds rex/init.lua), so the list is rebuilt here from `git status` the way
-- lazygit does it (pkg/gui/filetree). That assumes its defaults for
-- gui.separateStagedAndUnstagedFiles, fileTreeSortOrder and filterMode, and
-- this config's showRootItemInFileTree: false. lazygit-select.sh compares the
-- total with the footer, so a list built differently isn't trusted.

local target = arg[1]

local function git(...)
	local r = vim.system({ "git", ... }):wait()
	return r.code == 0 and r.stdout or ""
end

-- Like lazygit's filter: every word has to be in the path, ignoring case
-- unless the word has uppercase.
local function matches(path)
	for word in target:gmatch("%S+") do
		local hay = word:find("%u") and path or path:lower()
		if not hay:find(word, 1, true) then
			return false
		end
	end
	return true
end

local CONFLICTS = { UU = true, AA = true, DD = true, AU = true, UA = true, UD = true, DU = true }

local untracked = vim.trim(git("config", "status.showUntrackedFiles"))
local status = git("status", "--untracked-files=" .. (untracked ~= "" and untracked or "all"), "--porcelain", "-z")
local entries = vim.split(status, "\0", { plain = true, trimempty = true })
local files, conflicted = {}, {}
local i = 1
while entries[i] do
	local change, path = entries[i]:sub(1, 2), entries[i]:sub(4)
	-- A rename or copy is followed by the original path
	if change:find("^[RC]") then
		i = i + 1
	end
	local file = { change = change, path = (path:gsub("/$", "")) }
	if matches(file.path) then
		files[#files + 1] = file
		if CONFLICTS[change] then
			conflicted[#conflicted + 1] = file
		end
	end
	i = i + 1
end
-- With conflicts, lazygit lists only the conflicted files
if #conflicted > 0 then
	files = conflicted
end

-- The rows of one section: its number of rows and the target's, if it's there.
local function section(belongs)
	-- Folders are sorted among files by name, and their contents follow them:
	-- the same as sorting the paths with "/" before any other character.
	local paths = {}
	for _, f in ipairs(files) do
		if belongs(f.change) then
			paths[#paths + 1] = (f.path:gsub("/", "\1"))
		end
	end
	os.setlocale("C", "collate")
	table.sort(paths)

	-- What each folder has inside. One whose only child is another folder
	-- shares its row with it (a/b).
	local children, only_folders = {}, {}
	for _, p in ipairs(paths) do
		local seen_as_file, node = true, p
		while node do
			local parent = node:match("^(.*)\1[^\1]*$")
			if parent then
				children[parent] = children[parent] or {}
				children[parent][node] = true
				if seen_as_file then
					only_folders[parent] = false
				end
			end
			seen_as_file, node = false, parent
		end
	end

	-- A lone file one folder deep gets a single row (rex/init.lua)
	if #paths == 1 and select(2, paths[1]:gsub("\1", "")) == 1 then
		return 1, paths[1] == target:gsub("/", "\1") and 1 or nil
	end

	local rows, row, shown = 0, nil, {}
	for _, p in ipairs(paths) do
		local at = p:find("\1", 1, true)
		while at do
			local folder = p:sub(1, at - 1)
			if not shown[folder] then
				shown[folder] = true
				if only_folders[folder] == false or vim.tbl_count(children[folder]) > 1 then
					rows = rows + 1
				end
			end
			at = p:find("\1", at + 1, true)
		end
		rows = rows + 1
		if p == target:gsub("/", "\1") then
			row = rows
		end
	end
	return rows, row
end

local unstaged_rows, unstaged_row = section(function(change)
	return change:sub(2, 2) ~= " "
end)
local staged_rows, staged_row = section(function(change)
	return not change:find("^[ U?]") and not CONFLICTS[change]
end)

-- With a row in both sections, the unstaged one
local row = unstaged_row or (staged_row and unstaged_rows + staged_row)
if row then
	io.stdout:write(string.format("%d %d\n", row, unstaged_rows + staged_rows))
	io.stdout:flush()
end
-- cquit, not os.exit: see lazygit-current-file.lua
vim.cmd("cquit " .. (row and 0 or 1))
