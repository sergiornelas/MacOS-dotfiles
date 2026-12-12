-- Scroll the terminal by pages, like kitty_mod+u / kitty_mod+d, except in
-- Claude Code, which gets the key itself (scroll:halfPageUp/Down in
-- claude/keybindings.json).
--
-- An action, not a function binding: a key handler can't queue client
-- actions (client.scroll.*), and an action can't let the key fall through,
-- so in Claude Code it sends the key on with pane.send_key.

local util = require("util")

local function define(name, title, key, action)
	rex.action({
		name = name,
		title = title,
		description = action .. ", but in Claude Code sends " .. key .. " to it instead.",
		keywords = "scroll page claude",
		run = function(ctx)
			if ctx.block_id and util.claude_in(ctx, ctx.block_id) then
				rex.client.queue("pane.send_key", { key = key })
			else
				rex.client.queue(action)
			end
		end,
	})
end

define("scroll_page_up", "Scroll Page Up (Claude Aware)", "ctrl+shift+u", "client.scroll.page_up")
define("scroll_page_down", "Scroll Page Down (Claude Aware)", "ctrl+shift+d", "client.scroll.page_down")
