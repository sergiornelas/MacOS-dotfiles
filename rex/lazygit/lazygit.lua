-- Floating lazygit in Rex. Only defines actions; the keys are bound in init.lua
-- (tab → lazygit_toggle, ctrl+tab → lazygit_toggle with log, which opens it
-- filtered to the history of nvim's file). Loaded with require("lazygit.lazygit").
--
-- One lazygit per tab, in a floating layer. The key opens it in the focused
-- pane's directory; if it already exists, it shows and focuses it, and if it's
-- already focused, it minimizes it (it keeps running). Quitting lazygit with `q`
-- closes the layer. On minimize or quit, focus returns to the pane it was
-- opened/shown from. Opened or shown from an nvim whose file has changes (or
-- is new), the Files panel lands on that file (lazygit-select.sh).
-- Rex takes <tab>: inside the terminal use ctrl+i, which sends the same
-- character (same as in kitty, see kitty/open_lazygit.py).

local util = require("util")
local terminal_call = util.terminal_call
local window_of = util.window_of
local nvim_in = util.nvim_in
local ensure_fullscreen_zoom = util.ensure_fullscreen_zoom

local LAZYGIT_LABEL = "lazygit"
-- The float covers the whole Rex window ([x, y, w, h] fractions of the window).
local LAZYGIT_BOUNDS = { 0, 0, 1, 1 }

local function write_line(path, value)
	local f = io.open(path, "w")
	if f then
		f:write(value)
		f:close()
	end
end

local function read_line(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local value = f:read("*l")
	f:close()
	return value
end

-- Origin pane of each lazygit, in one file per block: the action reads it on
-- minimize and the wrapper on `q` (the config has no "program exited" event).
local function origin_file(lazygit_block)
	return "/tmp/rex-lazygit-" .. lazygit_block:gsub("^block:", "")
end

local function save_origin(lazygit_block, origin_block)
	write_line(origin_file(lazygit_block), origin_block)
end

local function read_origin(lazygit_block)
	return read_line(origin_file(lazygit_block))
end

-- The file a lazygit opened with ctrl+tab is filtered to (lazygit -f); no
-- file for the plain one.
local function filter_file(lazygit_block)
	return "/tmp/rex-lazygit-filter-" .. lazygit_block:gsub("^block:", "")
end

-- Marker that lazygit made the Rex window full size: on minimize or quit it's
-- shrunk back (the window is focused then, since the key was pressed in Rex).
local function zoom_file(lazygit_block)
	return "/tmp/rex-lazygit-zoom-" .. lazygit_block:gsub("^block:", "")
end

local function zoom(lazygit_block)
	local f = ensure_fullscreen_zoom() and io.open(zoom_file(lazygit_block), "w")
	if f then
		f:close()
	end
end

local function unzoom(lazygit_block)
	if os.remove(zoom_file(lazygit_block)) then
		rex.exec({ "/opt/homebrew/bin/yabai", "-m", "window", "--toggle", "zoom-fullscreen" }, { timeout = 2 })
	end
end

-- Runs lazygit and, if it exits cleanly (`q`), focuses the origin pane before
-- the layer closes, so Rex doesn't send focus to some other pane. If it fails,
-- the exit code is kept and the pane stays open showing the error. In both
-- cases the window is shrunk back if lazygit zoomed it.
-- rex/lazygit/lazygit.yml is loaded on top of the usual config.yml: it changes `e` to
-- open the file in the tab's nvim (rex/lazygit/lazygit-edit.fish).
-- $1, if given, is a file to show the history of (ctrl+tab). -sm normal keeps
-- the side panels narrow and gives the rest to the diff (filter mode otherwise
-- comes up with the commits enlarged), same as kitty.
local LAZYGIT_WRAPPER = [[
if [ -n "$1" ]; then set -- -f "$1" -sm normal; fi
lazygit "$@" --use-config-file "$(lazygit --print-config-dir)/config.yml,$HOME/.config/rex/lazygit/lazygit.yml"
status=$?
zoom="/tmp/rex-lazygit-zoom-${REX_BLOCK#block:}"
[ -f "$zoom" ] && rm -f "$zoom" && /opt/homebrew/bin/yabai -m window --toggle zoom-fullscreen
file="/tmp/rex-lazygit-${REX_BLOCK#block:}"
if [ "$status" -eq 0 ] && [ -s "$file" ]; then
	rex focus "$(cat "$file")" >/dev/null 2>&1
fi
rm -f "$file" "/tmp/rex-lazygit-filter-${REX_BLOCK#block:}"
exit "$status"
]]

local function contains(list, value)
	for _, v in ipairs(list or {}) do
		if v == value then
			return true
		end
	end
	return false
end

-- The pane's directory: the foreground process's (nvim, fish...) or, failing
-- that, the last one the shell reported, which comes as file://host/path (OSC 7).
local function cwd_of(ctx)
	if not ctx.block_id then
		return nil
	end
	local proc = terminal_call(ctx, ctx.block_id, "process")
	local cwd = proc and ((proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd))
	if cwd and cwd ~= "" then
		return cwd
	end
	local res = terminal_call(ctx, ctx.block_id, "pwd")
	local pwd = res and res.pwd
	if not pwd then
		return nil
	end
	pwd = pwd:gsub("^file://[^/]*", "")
	return (pwd:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end))
end

-- Whether lazygit is still running, or already exited (e.g. with an error
-- outside a git repo, which leaves the pane open showing the message).
local function lazygit_alive(ctx, block_id)
	local proc = terminal_call(ctx, block_id, "process")
	return proc ~= nil and proc.child ~= nil and proc.last_exit == nil
end

-- lazygit's directory (lazygit is the shell block's foreground program).
local function lazygit_cwd(ctx, block_id)
	local proc = terminal_call(ctx, block_id, "process")
	return proc and ((proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd))
end

-- If source_block holds an nvim, puts lazygit's Files panel on the file it's
-- editing when git sees a change in it (rex/lazygit/lazygit-select.sh). Runs
-- in the background: it waits for lazygit and types into it.
local function select_file(ctx, lazygit_block, source_block, cwd, mode)
	local nvim = source_block and nvim_in(ctx, source_block)
	if not (nvim and cwd and cwd ~= "") then
		return
	end
	rex.exec({
		"sh",
		"-c",
		'sh "$HOME/.config/rex/lazygit/lazygit-select.sh" "$@" >/dev/null 2>&1 &',
		"lazygit-select",
		lazygit_block,
		string.format("%d", nvim.pid),
		cwd,
		mode,
	}, { timeout = 2 })
end

-- For ctrl+tab: the file the nvim in block_id is editing, if git has history
-- for it. Otherwise nil, and that nvim says why (rex/lazygit/lazygit-history.sh).
local function history_file(ctx, block_id)
	local nvim = block_id and nvim_in(ctx, block_id)
	if not nvim then
		return nil
	end
	local r = rex.exec({
		"sh",
		"-c",
		'sh "$HOME/.config/rex/lazygit/lazygit-history.sh" "$@"',
		"lazygit-history",
		string.format("%d", nvim.pid),
	}, { timeout = 3 })
	local file = r and r.ok and r.code == 0 and (r.stdout or ""):gsub("%s+$", "")
	return (file and file ~= "") and file or nil
end

local function find_lazygit_layer(window)
	for _, layer in ipairs(window.layers or {}) do
		if layer.kind ~= "tiled" then
			for _, block in ipairs(layer.blocks or {}) do
				if block.label == LAZYGIT_LABEL then
					local ids = {}
					for _, b in ipairs(layer.blocks) do
						ids[#ids + 1] = b.block_id
					end
					return layer, ids, block.block_id
				end
			end
		end
	end
end

rex.action({
	name = "lazygit_toggle",
	title = "Toggle Lazygit",
	description = "Opens, shows or minimizes lazygit in a floating layer of the current tab. With log, filtered to the history of nvim's file.",
	keywords = "lazygit git float floating toggle history log",
	args = { log = "boolean?" },
	run = function(ctx, args)
		local log = args and args.log
		local view, err = rex.session.view({})
		if not view then
			rex.log("error", "lazygit_toggle: " .. tostring(err))
			return
		end

		local window
		for _, w in ipairs(view.windows or {}) do
			if w.window_id == view.active_window_id then
				window = w
			end
		end
		if not window then
			return
		end

		local layer, block_ids, lazygit_block = find_lazygit_layer(window)
		local function close_lazygit()
			rex.session.close_layer({ layer_id = layer.layer_id })
			os.remove(origin_file(lazygit_block))
			os.remove(filter_file(lazygit_block))
			layer = nil
		end
		if layer and not lazygit_alive(ctx, lazygit_block) then
			close_lazygit()
		end

		local focused = layer and contains(block_ids, window.focused_block_id)
		-- Either key on a lazygit in view minimizes it (it keeps running).
		if layer and layer.state ~= "minimized" and focused then
			rex.session.set_layer_state({ layer_id = layer.layer_id, state = "minimized" })
			unzoom(lazygit_block)
			local origin = read_origin(lazygit_block)
			if origin then
				rex.session.focus_block({ block_id = origin })
			end
			return
		end

		-- The pane the key was pressed in becomes the origin.
		local origin = (not focused and (window.focused_block_id or ctx.block_id)) or read_origin(lazygit_block)
		-- ctrl+tab: the file to show the history of. With none, nvim already said
		-- why and nothing opens.
		local want
		if log then
			want = history_file(ctx, origin)
			if not want then
				return
			end
		end

		-- One lazygit per tab: one showing something else (plain vs. a file's
		-- history, or another file's) is replaced. If it had made the window
		-- full size, the new one inherits that, to shrink it back on its exit.
		local zoomed
		if layer and read_line(filter_file(lazygit_block)) ~= want then
			zoomed = os.remove(zoom_file(lazygit_block)) and true
			close_lazygit()
		end

		if layer then
			if origin then
				save_origin(lazygit_block, origin)
			end
			zoom(lazygit_block)
			-- Layers created with other bounds (or moved) go back to full size
			rex.session.resize_layer({ layer_id = layer.layer_id, bounds = LAZYGIT_BOUNDS })
			rex.session.set_layer_state({ layer_id = layer.layer_id, state = "normal", focus = true })
			if not want then
				select_file(ctx, lazygit_block, origin, lazygit_cwd(ctx, lazygit_block), "show")
			end
			return
		end

		local options = { command = { "sh", "-c", LAZYGIT_WRAPPER } }
		if want then
			-- $0 and $1 of the wrapper
			options.command[4] = "lazygit"
			options.command[5] = want
		end
		-- A file's history opens in that file's repo.
		local cwd = want and want:match("^(.*)/[^/]*$") or cwd_of(ctx)
		if cwd and cwd ~= "" then
			options.cwd = cwd
		end
		zoomed = ensure_fullscreen_zoom() or zoomed
		local created, new_err = rex.session.new_layer({
			window_id = window.window_id,
			bounds = LAZYGIT_BOUNDS,
			focus = true,
			layout = {
				block = {
					flavor = "com.superlogical.terminal.shell",
					label = LAZYGIT_LABEL,
					options = options,
				},
			},
		})
		if new_err then
			rex.log("error", "lazygit_toggle: " .. tostring(new_err))
		elseif created.block_ids and created.block_ids[1] then
			local block = created.block_ids[1]
			if origin then
				save_origin(block, origin)
			end
			if zoomed then
				io.open(zoom_file(block), "w"):close()
			end
			if want then
				write_line(filter_file(block), want)
			else
				select_file(ctx, block, origin, cwd, "new")
			end
		end
	end,
})

-- `e` in lazygit: open the file in the tab's nvim, not inside the float.
-- Used by rex/lazygit/lazygit-edit.fish, which runs inside the lazygit pane
-- (ctx.block_id is that pane):
--   rex do lazygit_editors              the candidate nvims
--   rex do lazygit_show_editor ...      minimize lazygit and focus the editor

rex.action({
	name = "lazygit_editors",
	title = "Lazygit: Editors",
	description = "The nvims in lazygit's tab: the origin pane's first, then the rest.",
	category = "Lazygit",
	run = function(ctx)
		local editors = {}
		local view = rex.session.view({})
		local window, layer = window_of(view or {}, ctx.block_id)
		if not window then
			return { editors = editors }
		end
		local seen = {}
		local function add(block_id)
			if block_id and not seen[block_id] and block_id ~= ctx.block_id then
				seen[block_id] = true
				local nvim = nvim_in(ctx, block_id)
				if nvim then
					editors[#editors + 1] = nvim
				end
			end
		end
		add(read_origin(ctx.block_id))
		for _, l in ipairs(window.layers or {}) do
			if l.layer_id ~= layer.layer_id then
				for _, b in ipairs(l.blocks or {}) do
					add(b.block_id)
				end
			end
		end
		return { editors = editors }
	end,
})

rex.action({
	name = "lazygit_show_editor",
	title = "Lazygit: Show Editor",
	description = "Minimizes lazygit and focuses block_id; without block_id, opens argv in a split next to the origin pane.",
	category = "Lazygit",
	args = { block_id = "string?", argv = "array?", cwd = "string?" },
	run = function(ctx, args)
		args = args or {}
		local view = rex.session.view({})
		local window, layer = window_of(view or {}, ctx.block_id)
		if not window then
			return
		end

		local target = args.block_id
		if not target and args.argv then
			local anchor = read_origin(ctx.block_id)
			if not anchor or not window_of(view, anchor) then
				anchor = nil
				for _, l in ipairs(window.layers or {}) do
					if l.kind == "tiled" and l.blocks and l.blocks[1] then
						anchor = l.blocks[1].block_id
					end
				end
			end
			local created, err = rex.session.new_split({
				anchor_id = anchor,
				window_id = (not anchor) and window.window_id or nil,
				direction = "horizontal",
				side = "after",
				layout = {
					block = {
						flavor = "com.superlogical.terminal.shell",
						label = "nvim",
						options = { command = args.argv, cwd = args.cwd },
					},
				},
			})
			if err then
				rex.log("error", "lazygit_show_editor: " .. tostring(err))
				return
			end
			target = created.block_ids and created.block_ids[1]
		end

		if layer.kind ~= "tiled" then
			rex.session.set_layer_state({ layer_id = layer.layer_id, state = "minimized" })
			unzoom(ctx.block_id)
		end
		if target then
			rex.session.focus_block({ block_id = target })
		end
	end,
})
