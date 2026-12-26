-- Floating lazygit in Rex. Only defines actions; the keys are bound in init.lua
-- (tab → lazygit_toggle; ctrl+tab → lazygit_toggle with log, which shows the
-- history of nvim's file, or of the selected lines in visual mode). Loaded
-- with require("lazygit.lazygit").
--
-- One lazygit per tab, in a floating layer. The key opens it in the focused
-- pane's directory; if it already exists, it shows and focuses it, and pressed
-- inside lazygit it does nothing. Quitting lazygit with `q` closes the layer
-- and returns focus to the pane it was opened/shown from; `e` closes it too,
-- and focuses the nvim that got the file. Opened or shown from an nvim whose
-- file has changes (or is new), the Files panel lands on that file
-- (lazygit-select.sh).
-- Rex takes <tab>: inside the terminal use ctrl+i, which sends the same
-- character.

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

-- Origin pane of each lazygit, in one file per block: the actions read it on
-- `e` and the wrapper on `q` (the config has no "program exited" event).
local function origin_file(lazygit_block)
	return "/tmp/rex-lazygit-" .. lazygit_block:gsub("^block:", "")
end

local function save_origin(lazygit_block, origin_block)
	write_line(origin_file(lazygit_block), origin_block)
end

local function read_origin(lazygit_block)
	return read_line(origin_file(lazygit_block))
end

-- Marker that a lazygit was sent to a file's history (ctrl+tab): showing it
-- with a plain tab then leaves it as it is, instead of moving it to nvim's
-- file in the Files panel.
local function filter_file(lazygit_block)
	return "/tmp/rex-lazygit-filter-" .. lazygit_block:gsub("^block:", "")
end

-- Every lazygit listens here (lazygit --listen), so ctrl+tab hands it its
-- request (lazygit --server) instead of starting a new one, which would lose
-- what it was doing and load the commits again.
-- Same path as in LAZYGIT_WRAPPER.
local function socket_file(lazygit_block)
	return "/tmp/rex-lazygit-sock-" .. lazygit_block:gsub("^block:", "")
end

-- Marker that lazygit made the Rex window full size: on `e` or quit it's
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
-- rex/lazygit/lazygit.yml overrides the usual config.yml (and any repo
-- config): it changes `e` to open the file in the tab's nvim
-- (rex/lazygit/lazygit-edit.fish).
-- The arguments, if any, are the request of ctrl+tab. lazygit listens at the
-- socket for the next ones.
local LAZYGIT_WRAPPER = [[
sock="/tmp/rex-lazygit-sock-${REX_BLOCK#block:}"
lazygit "$@" --listen "$sock" --override-config-file "$HOME/.config/rex/lazygit/lazygit.yml"
status=$?
zoom="/tmp/rex-lazygit-zoom-${REX_BLOCK#block:}"
[ -f "$zoom" ] && rm -f "$zoom" && /opt/homebrew/bin/yabai -m window --toggle zoom-fullscreen
file="/tmp/rex-lazygit-${REX_BLOCK#block:}"
if [ "$status" -eq 0 ] && [ -s "$file" ]; then
	rex focus "$(cat "$file")" >/dev/null 2>&1
fi
rm -f "$file" "$sock" "/tmp/rex-lazygit-filter-${REX_BLOCK#block:}"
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
		nvim.block_id,
	}, { timeout = 2 })
end

-- For ctrl+tab: what the nvim in block_id is looking at, if git has history
-- for its file: { file, range }, range being "<start>,<end>" of a visual
-- selection or nil. Otherwise nil, and that nvim says why
-- (rex/lazygit/lazygit-history.sh).
local function history_request(ctx, block_id)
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
		nvim.block_id,
	}, { timeout = 3 })
	if not (r and r.ok and r.code == 0) then
		return nil
	end
	local file, range = (r.stdout or ""):match("^([^\n]+)\n?([^\n]*)")
	if not file then
		return nil
	end
	return { file = file, range = range ~= "" and range or nil }
end

-- The lazygit arguments of a request: the file's history, or of its lines.
-- Accepted at startup and by --server.
local function request_args(request)
	local a = { "--filter=" .. request.file }
	if request.range then
		a[#a + 1] = "--line-range=" .. request.range
	end
	return a
end

-- Hands a request to the lazygit running in lazygit_block. Returns lazygit
-- --server's exit code: 0 accepted, 3 nobody listens (it quit, or was started
-- before --listen), 1 rejected (a popup open, an operation in progress...).
-- A lazygit that takes it switches to half screen mode: there's no -sm for a
-- running one (ctrl+g goes back to normal).
local function send_request(lazygit_block, request)
	local argv = { "/opt/homebrew/bin/lazygit", "--server=" .. socket_file(lazygit_block) }
	for _, a in ipairs(request_args(request)) do
		argv[#argv + 1] = a
	end
	local r = rex.exec(argv, { timeout = 7 })
	if not (r and r.ok) then
		rex.log("error", "lazygit_toggle: lazygit --server didn't run")
		return 1
	end
	if r.code ~= 0 and r.code ~= 3 then
		rex.log("warn", "lazygit_toggle: " .. ((r.stderr or ""):gsub("%s+$", "")))
	end
	return r.code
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
	description = "Opens, shows or minimizes lazygit in a floating layer of the current tab. With log, filtered to the history of nvim's file (or of its selected lines).",
	keywords = "lazygit git float floating toggle history log",
	args = { log = "boolean?" },
	run = function(ctx, args)
		args = args or {}
		-- ctrl+tab in Claude Code (no nvim, so no history to show) goes to it
		-- instead: chat:cycleMode in claude/keybindings.json. Like scroll.lua.
		if args.log and ctx.block_id and util.claude_in(ctx, ctx.block_id) then
			rex.client.queue("pane.send_key", { key = "ctrl+tab" })
			return
		end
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
		-- Either key pressed inside a lazygit in view does nothing.
		if layer and layer.state ~= "minimized" and (focused or contains(block_ids, ctx.block_id)) then
			return
		end

		-- The pane the key was pressed in becomes the origin.
		local origin = (not focused and (window.focused_block_id or ctx.block_id)) or read_origin(lazygit_block)
		-- ctrl+tab: the file (and lines) to show the history of. With none,
		-- nvim already said why and nothing opens.
		local request
		if args.log then
			request = history_request(ctx, origin)
			if not request then
				return
			end
		end

		-- One lazygit per tab: a request goes to the one there is. Only if it
		-- doesn't listen (it predates --listen) is it replaced; if it had made
		-- the window full size, the new one inherits that, to shrink it back on
		-- its exit. A rejected request (e.g. a commit message being typed) still
		-- shows it, so its popup says why.
		local zoomed
		if layer and request then
			if send_request(lazygit_block, request) == 3 then
				zoomed = os.remove(zoom_file(lazygit_block)) and true
				close_lazygit()
			else
				write_line(filter_file(lazygit_block), "1")
			end
		end

		if layer then
			if origin then
				save_origin(lazygit_block, origin)
			end
			zoom(lazygit_block)
			-- Layers created with other bounds (or moved) go back to full size
			rex.session.resize_layer({ layer_id = layer.layer_id, bounds = LAZYGIT_BOUNDS })
			rex.session.set_layer_state({ layer_id = layer.layer_id, state = "normal", focus = true })
			-- A plain tab leaves a history as it is.
			if not request and not read_line(filter_file(lazygit_block)) then
				select_file(ctx, lazygit_block, origin, lazygit_cwd(ctx, lazygit_block), "show")
			end
			return
		end

		local options = { command = { "sh", "-c", LAZYGIT_WRAPPER } }
		if request then
			-- $0, then $@ of the wrapper. -sm normal keeps the side panels
			-- narrow and gives the rest to the diff (--filter otherwise comes up
			-- in half screen mode, with the commits enlarged).
			options.command[4] = "lazygit"
			for _, a in ipairs(request_args(request)) do
				options.command[#options.command + 1] = a
			end
			options.command[#options.command + 1] = "-sm"
			options.command[#options.command + 1] = "normal"
		end
		-- A file's history opens in that file's repo.
		local cwd = request and request.file:match("^(.*)/[^/]*$") or cwd_of(ctx)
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
			if request then
				write_line(filter_file(block), "1")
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
--   rex do lazygit_show_editor ...      focus the editor and close lazygit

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
	description = "Focuses block_id and closes lazygit; without block_id, opens argv in a split next to the origin pane.",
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

		-- Focus first, so closing the layer doesn't send it to some other pane.
		if target then
			rex.session.focus_block({ block_id = target })
		end
		-- Closing kills lazygit, its wrapper and the script that called this, so
		-- it goes last and the wrapper's cleanup is done here.
		if layer.kind ~= "tiled" then
			unzoom(ctx.block_id)
			os.remove(origin_file(ctx.block_id))
			os.remove(filter_file(ctx.block_id))
			os.remove(socket_file(ctx.block_id))
			rex.session.close_layer({ layer_id = layer.layer_id })
		end
	end,
})
