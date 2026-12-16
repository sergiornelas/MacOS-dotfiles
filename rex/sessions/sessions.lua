-- Fixed sessions (notes, nvim, config, spreadsheet, calendar, ui).
-- Only defines actions; keys are bound in init.lua. Loaded with require("sessions.sessions").
--
-- session_goto name=X  goes to the session labeled X. If it doesn't exist it
--                      creates it with one tab running its command in its
--                      directory; if it exists but is empty (the program exited,
--                      Rex keeps the session with no tabs), it opens the tab again.
-- session_last         goes back to the last session you were in, however you
--                      left it (these keys, cmd+k, the sidebar). It uses the
--                      server's focus history; with no history it falls back to
--                      Rex's session.previous.

local HOME = os.getenv("HOME")

local SESSIONS = {
	notes = { title = "Notes", cwd = HOME .. "/notes", cmd = "exec nvim" },
	nvim = { title = "Neovim", cwd = HOME .. "/.config/nvim", cmd = "exec nvim" },
	config = { title = "Config", cwd = HOME .. "/.config", cmd = "exec nvim" },
	spreadsheet = {
		title = "Spreadsheet",
		cwd = HOME .. "/notes/data",
		cmd = "source ~/.config/rex/sessions/spreadsheet.fish",
	},
	-- unbuffer (brew install expect) gives cal a tty, so it still highlights
	-- today when piped to less. Quitting less with `q` ends the command and
	-- closes the pane.
	calendar = { title = "Calendar", cwd = HOME, cmd = "unbuffer cal -y | less -R" },
	-- Several tabs: each one inherits the session's cwd unless it sets its own.
	-- A tab without cmd is a plain shell.
	ui = {
		cwd = HOME .. "/Desktop/bwell/ui-platform",
		tabs = {
			{ title = "UI Platform" },
			-- `exec fish` keeps the tab open with a shell when Storybook stops
			-- (an error or ctrl+c), so you see why and can run it again.
			{ title = "Storybook", cmd = "npx nx run ui-toolkit:storybook-dev; exec fish" },
		},
	},
}

local function find_session(pred)
	local res = rex.call("session.list", {})
	for _, s in ipairs((res or {}).sessions or {}) do
		if pred(s) then
			return s
		end
	end
end

local function window_spec(tab, cwd)
	local command = { "fish", "--interactive", "--login" }
	if tab.cmd then
		table.insert(command, "-c")
		table.insert(command, tab.cmd)
	end
	return {
		window_label = tab.title,
		layout = {
			block = {
				flavor = "com.superlogical.terminal.shell",
				options = {
					command = command,
					cwd = tab.cwd or cwd,
				},
			},
		},
	}
end

-- One window per tab; a session without tabs is a single tab built from its
-- own title and cmd.
local function window_specs(spec)
	local specs = {}
	for _, tab in ipairs(spec.tabs or { spec }) do
		table.insert(specs, window_spec(tab, spec.cwd))
	end
	return specs
end

-- Shows the session in the client that ran the action.
local function switch_to(ctx, session_id)
	if session_id ~= ctx.session_id then
		rex.client.queue("session.select", { session_id = session_id })
	end
end

rex.action({
	name = "session_goto",
	title = "Session: Go To",
	description = "Goes to a fixed session (notes, nvim, config, spreadsheet, calendar, ui), creating it or its tabs if needed.",
	category = "Sessions",
	args = { name = "string" },
	run = function(ctx, args)
		local spec = SESSIONS[args.name]
		if not spec then
			error("unknown session: " .. tostring(args.name), 0)
		end

		local session = find_session(function(s)
			return s.label == args.name
		end)

		local session_id
		-- The last window created becomes the active one; we go back to the first.
		local first_window_id
		if session then
			session_id = session.session_id
			-- Acting on another session needs this connection attached to it.
			-- Never detach afterwards: from a key binding this is the app's own
			-- connection, and detaching it breaks the app's terminals in that
			-- session ("stream is not attached to session").
			local attached, aerr = rex.call("session.attach", { session_id = session_id })
			if aerr then
				error(aerr, 0)
			end
			local view = attached.view
			if not (view and view.windows and #view.windows > 0) then
				for _, w in ipairs(window_specs(spec)) do
					local res, err = rex.session.new_window({
						session_id = session_id,
						window_label = w.window_label,
						layout = w.layout,
					})
					if err then
						error(err, 0)
					end
					first_window_id = first_window_id or res.window_id
				end
			end
		else
			local created, err = rex.call("session.create", {
				label = args.name,
				initial_windows = window_specs(spec),
			})
			if err then
				error(err, 0)
			end
			session_id = created.session_id
			first_window_id = created.initial_windows[1].window_id
			if spec.tabs then
				-- Focusing a tab below needs the attach too (same rule as above).
				local _, aerr = rex.call("session.attach", { session_id = session_id })
				if aerr then
					error(aerr, 0)
				end
			end
		end

		if first_window_id and spec.tabs then
			local _, ferr = rex.call("session.focus_window", {
				session_id = session_id,
				window_id = first_window_id,
			})
			if ferr then
				error(ferr, 0)
			end
		end

		switch_to(ctx, session_id)
		return { session_id = session_id }
	end,
})

rex.action({
	name = "session_last",
	title = "Session: Go Back",
	description = "Goes back to the last session you were in, however you left it.",
	category = "Sessions",
	run = function(ctx)
		-- The server records every focus change (server/0.1.0-preview.22), so
		-- this sees switches made with cmd+k or the sidebar too. It also focuses
		-- the pane you were last in there, which session.select then shows.
		local res = rex.call("focus_history.reverse", { not_session_id = ctx.session_id })
		if res and res.reversed and res.session_id then
			switch_to(ctx, res.session_id)
		else
			rex.client.queue("session.previous")
		end
	end,
})
