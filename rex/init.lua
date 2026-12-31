-- Rex config: https://www.superlogical.com/rex/docs/customize/config
--
-- Only key bindings live here. Each feature's logic lives in its own module,
-- which defines actions with rex.action:
--   lazygit/lazygit.lua        lazygit_toggle, lazygit_editors, lazygit_show_editor
--   claude.lua                 claude_toggle, claude_fullscreen
--   scrollback/scrollback.lua  scrollback_open, focus_next, focus_previous
--   sessions/sessions.lua      session_goto, session_last
--   panes/panes.lua            pane_swap_next, pane_swap_previous
--   scroll.lua                 scroll_page_up, scroll_page_down
--   window_title/start.lua     names each tab after its Claude session (no actions)
--   util.lua                   shared helpers

-- restart config:
-- rex config reload

require("lazygit.lazygit")
require("claude")
require("scrollback.scrollback")
require("sessions.sessions")
require("panes.panes")
require("scroll")
require("window_title.start")

-- Fixed sessions (sessions.lua), behind the prefix ctrl+space. Then a key
-- picks the session, e.g. ctrl+space > o. The key works with or without ctrl
-- held, so pressing the three keys quickly (ctrl+space > ctrl+o) also works.
-- Escape cancels the sequence.
local session_prefix = "ctrl+space>"
local function bind_session(key, action, args)
	rex.bind(session_prefix .. key, action, args)
	rex.bind(session_prefix .. "ctrl+" .. key, action, args)
end
bind_session("o", "session_goto", { name = "notes" })
bind_session("n", "session_goto", { name = "nvim" })
bind_session("s", "session_goto", { name = "config" })
bind_session("e", "session_goto", { name = "spreadsheet" })
bind_session("c", "session_goto", { name = "calendar" })
bind_session("j", "session_last")
bind_session("u", "session_goto", { name = "ui-platform" })

-- Tabs
rex.bind("ctrl+shift+t", "client.tab.new")
-- Replace the default pane.focus_previous / pane.focus_next (use ctrl+shift+i/o)
rex.bind("ctrl+shift+,", "client.tab.move.backward")
rex.bind("ctrl+shift+.", "client.tab.move.forward")
-- Same as the defaults shift+cmd+[ / shift+cmd+] and ctrl+(shift+)tab
rex.bind("ctrl+shift+i", "client.tab.previous")
rex.bind("ctrl+shift+o", "client.tab.next")

-- Panes. Like pane.focus_previous / pane.focus_next, but from the scrollback
-- pager they close it and go to the pane next to the one under it (scrollback.lua)
rex.bind("ctrl+shift+k", "focus_previous")
rex.bind("ctrl+shift+j", "focus_next")
-- New pane (best-fit split, Rex's default on cmd+enter)
rex.bind("ctrl+shift+n", "pane.split.auto")
-- Zoom the current pane to fill the tab, again to restore. Replaces the
-- default pane.split.auto on cmd+enter (zoom's default is shift+cmd+enter)
rex.bind("ctrl+shift+l", "pane.zoom")
-- Swap with the next / previous pane, like kitty_mod+f / kitty_mod+b (panes.lua)
rex.bind("ctrl+shift+f", "pane_swap_next")
rex.bind("ctrl+shift+b", "pane_swap_previous")

-- Resize mode. Exclusive: keys the mode doesn't bind
-- do nothing, so nothing gets typed into the terminal while resizing.
rex.mode("resize", { exclusive = true })
rex.bind("ctrl+shift+r", "client.mode.enter", { name = "resize" })
for _, dir in ipairs({ { "h", "left" }, { "j", "down" }, { "k", "up" }, { "l", "right" } }) do
	local key, direction = dir[1], dir[2]
	rex.bind("resize/" .. key, "pane.resize", { direction = direction })
	rex.bind("resize/" .. direction, "pane.resize", { direction = direction })
	-- Hold shift for bigger steps
	rex.bind("resize/shift+" .. key, "pane.resize", { direction = direction, amount = 15 })
	rex.bind("resize/shift+" .. direction, "pane.resize", { direction = direction, amount = 15 })
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/esc", "client.mode.exit")
rex.bind("resize/enter", "client.mode.exit")

-- Floating lazygit (lazygit.lua). No Rex default, but it takes <tab> from the
-- terminal: inside it, ctrl+i acts as <tab>.
rex.bind("tab", "lazygit_toggle")
-- The same, filtered to the history of the file open in nvim (in visual mode,
-- of the selected lines). Replaces the default client.tab.next (still on
-- ctrl+shift+] and shift+cmd+]).
rex.bind("ctrl+tab", "lazygit_toggle", { log = true })

-- Claude Code in a split next to nvim (claude.lua)
rex.bind("ctrl+shift+space", "claude_toggle")

-- Scrollback in nvim on top of the pane (scrollback.lua)
rex.bind("ctrl+shift+y", "scrollback_open")

-- Scroll the terminal by pages, like kitty_mod+u / kitty_mod+d. In Claude Code
-- the key goes to it instead (scroll.lua)
rex.bind("ctrl+shift+u", "scroll_page_up")
rex.bind("ctrl+shift+d", "scroll_page_down")
