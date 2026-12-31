-- Names each tab after the Claude Code session in it. Rex's default tab name
-- follows the focused pane's title, so it changed whenever focus left Claude
-- (e.g. to "Neovim ~/.config"). This keeps the tab labeled with Claude's title,
-- which is the session name (/rename) or the summary Claude gives it.
--
-- When the tab no longer has Claude (it exited or its pane closed), the label
-- goes back to Rex's default. A label set by hand is only replaced while the
-- tab has Claude, and is never cleared.
--
-- It's a script, not a module of init.lua: Rex 1.0.1 ignores rex.on handlers
-- in init.lua ("Handlers in init.lua run from a later version of Rex"). It runs
-- as `rex do <this file> --all`, started by window_title/start.lua each time
-- the config loads; --all makes it hear every session, not only one.

-- Labels this script set, by window: { block_id = <Claude's block>, label = ... }.
-- Lost when the script restarts; the next sync picks the windows up again.
local managed = {}

-- Claude Code sets its own process name to its version, e.g. "2.1.358".
local function is_claude(owner)
	local name = owner and owner.name or ""
	return name:match("^%d+%.%d+%.%d+") ~= nil or name == "claude"
end

-- Claude's title for the block, or nil if Claude isn't the one that set it.
local function claude_title(session_id, block_id)
	local t = rex.call("com.superlogical.terminal.title", {
		session_id = session_id,
		block_id = block_id,
		args = {},
	})
	if not (t and is_claude(t.owner)) then
		return nil
	end
	-- Drop a leading status glyph (spinner, ✳) followed by a space.
	local title = (t.title or ""):gsub("^[\128-\255]+%s+", "")
	if title == "" or title == "Claude Code" then
		return nil
	end
	return title
end

local function set_label(session_id, window_id, label)
	rex.call("session.set_window_label", {
		session_id = session_id,
		window_id = window_id,
		label = label,
	})
end

local function sync(session_id)
	if not session_id then
		return
	end
	local view = rex.call("session.view", { session_id = session_id })
	local listed = rex.call("session.list_blocks", { session_id = session_id })
	if not (view and listed) then
		return
	end

	local focused = {}
	for _, w in ipairs(view.windows or {}) do
		focused[w.window_id] = w.focused_block_id
	end

	-- The Claude title for each window. A placed block names its own window;
	-- a detached one (claudecode.nvim hides Claude that way) keeps the window
	-- it named before. The focused pane wins when a tab has several.
	local wanted = {}
	for _, b in ipairs(listed.blocks or {}) do
		local window_id = b.window_id
		if not window_id then
			for wid, m in pairs(managed) do
				if m.block_id == b.block_id then
					window_id = wid
				end
			end
		end
		if window_id then
			local title = claude_title(session_id, b.block_id)
			if title and (not wanted[window_id] or focused[window_id] == b.block_id) then
				wanted[window_id] = { block_id = b.block_id, label = title }
			end
		end
	end

	for _, w in ipairs(view.windows or {}) do
		local want, m = wanted[w.window_id], managed[w.window_id]
		if want then
			if w.label ~= want.label then
				set_label(session_id, w.window_id, want.label)
			end
			managed[w.window_id] = want
		elseif m then
			-- Only undo our own label; leave one renamed by hand since.
			if w.label == m.label then
				set_label(session_id, w.window_id, "")
			end
			managed[w.window_id] = nil
		end
	end
end

local function on_event(ctx, ev)
	sync(ev.session_id or ctx.session_id)
end

-- Claude renamed or exited (the shell takes the title back).
rex.on("terminal.title_changed", on_event)
-- Panes closed, moved, detached or reattached. Our own label change also sends
-- it, but the second sync finds nothing to change.
rex.on("session_view_changed", on_event)
rex.on("window_closed", function(_, ev)
	managed[ev.window_id] = nil
end)
