-- Fixed sessions, like kitty's goto_session (kitty/sessions/*.kitty-session).
-- Only defines actions; keys are bound in init.lua. Loaded with require("sessions.sessions").
--
-- session_goto name=X  goes to the session labeled X. If it doesn't exist it
--                      creates it with one tab running its command in its
--                      directory; if it exists but is empty (the program exited,
--                      Rex keeps the session with no tabs), it opens the tab again.
-- session_last         goes back to the last session you were in, like kitty's
--                      goto_session -1, however you left it (these keys, cmd+k,
--                      the sidebar). It uses the server's focus history; with no
--                      history it falls back to Rex's session.previous.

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
}

local function find_session(pred)
	local res = rex.call("session.list", {})
	for _, s in ipairs((res or {}).sessions or {}) do
		if pred(s) then
			return s
		end
	end
end

local function window_spec(spec)
	return {
		window_label = spec.title,
		layout = {
			block = {
				flavor = "com.superlogical.terminal.shell",
				options = {
					command = { "fish", "--interactive", "--login", "-c", spec.cmd },
					cwd = spec.cwd,
				},
			},
		},
	}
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
	description = "Goes to a fixed session (notes, nvim, config, spreadsheet, calendar), creating it or its tab if needed.",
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
				local w = window_spec(spec)
				local _, err = rex.session.new_window({
					session_id = session_id,
					window_label = w.window_label,
					layout = w.layout,
				})
				if err then
					error(err, 0)
				end
			end
		else
			local created, err = rex.call("session.create", {
				label = args.name,
				initial_windows = { window_spec(spec) },
			})
			if err then
				error(err, 0)
			end
			session_id = created.session_id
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
