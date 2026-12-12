-- ctrl+shift+space for Claude Code. The pane itself belongs to claudecode.nvim's
-- "rex" provider, which labels the block "claudecode:<nvim pid>" and hides it by
-- detaching it. This key hides it by zooming nvim over it instead (Claude keeps
-- its width), and the provider sees that as hidden too.
--
-- Only defines the action; the key is bound in init.lua. Loaded with
-- require("claude").

local util = require("util")

local PREFIX = "claudecode:"

-- A tab's Claude block, looked up in its tiled layer.
local function find_claude(window)
	for _, layer in ipairs(window.layers or {}) do
		if layer.kind == "tiled" then
			for _, b in ipairs(layer.blocks or {}) do
				if type(b.label) == "string" and b.label:sub(1, #PREFIX) == PREFIX then
					return b.block_id
				end
			end
		end
	end
end

-- The tab's editor: the first nvim among the splits or, if there's none, the
-- first pane that isn't Claude.
local function find_editor(ctx, window, claude)
	local fallback
	for _, layer in ipairs(window.layers or {}) do
		if layer.kind == "tiled" then
			for _, b in ipairs(layer.blocks or {}) do
				if b.block_id ~= claude then
					if util.nvim_in(ctx, b.block_id) then
						return b.block_id
					end
					fallback = fallback or b.block_id
				end
			end
		end
	end
	return fallback
end

local function unzoom(window)
	if window.tiled_zoomed_block_id then
		rex.session.zoom_block({ block_id = window.tiled_zoomed_block_id, zoom = false })
	end
end

local function show(window, claude)
	unzoom(window)
	util.ensure_fullscreen_zoom()
	rex.session.focus_block({ block_id = claude })
end

local function hide(ctx, window, claude)
	local editor = find_editor(ctx, window, claude)
	if not editor then
		return
	end
	rex.session.focus_block({ block_id = editor })
	rex.session.zoom_block({ block_id = editor, zoom = true })
end

-- ctrl+shift+space:
--   * no Claude in the tab's layout (none, or the provider detached it): types
--     :ClaudeCode into nvim, which opens it or places it back;
--   * Claude hidden (another pane zoomed): shows and focuses it;
--   * Claude visible: focuses nvim and zooms it.
rex.action({
	name = "claude_toggle",
	title = "Toggle Claude",
	description = "Shows or hides the tab's Claude Code pane; if there is none, opens it from nvim.",
	category = "Claude",
	keywords = "claude code ai agent toggle",
	run = function(ctx)
		local view = rex.session.view({})
		local window = util.window_of(view, ctx.block_id)
		if not window then
			for _, w in ipairs((view or {}).windows or {}) do
				if w.window_id == view.active_window_id then
					window = w
				end
			end
		end
		if not window then
			return
		end

		local claude = find_claude(window)
		if not claude then
			local editor = (ctx.block_id and util.nvim_in(ctx, ctx.block_id)) and ctx.block_id
				or find_editor(ctx, window, nil)
			if editor and util.nvim_in(ctx, editor) then
				util.terminal_call(ctx, editor, "write", { data = "\27:ClaudeCode\r" })
			end
			return
		end

		local zoomed = window.tiled_zoomed_block_id
		if zoomed and zoomed ~= claude then
			show(window, claude)
		else
			hide(ctx, window, claude)
		end
	end,
})

-- nvim (claudecode_rex.lua) calls it after opening or showing Claude.
rex.action({
	name = "claude_fullscreen",
	title = "Claude: Fullscreen",
	category = "Claude",
	run = function()
		util.ensure_fullscreen_zoom()
	end,
})
