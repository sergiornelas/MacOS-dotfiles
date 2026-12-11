-- Swap the focused pane with the next / previous one, like kitty's
-- move_window_forward / move_window_backward (kitty_mod+f / kitty_mod+b).
-- Counts in focus order (the same order as pane.focus_next) within the
-- focused pane's layer, wrapping around. The pane keeps focus as it moves.

local window_of = require("util").window_of

local function swap_step(ctx, step)
	local view = rex.session.view({})
	local _, layer = window_of(view, ctx.block_id)
	local blocks = (layer or {}).blocks or {}
	if #blocks < 2 then
		return
	end
	for i, b in ipairs(blocks) do
		if b.block_id == ctx.block_id then
			local other = blocks[(i - 1 + step) % #blocks + 1].block_id
			local _, err = rex.session.swap_blocks({ block_id = ctx.block_id, other_block_id = other })
			if err then
				rex.log("error", "pane_swap: " .. tostring(err))
			end
			return
		end
	end
end

rex.action({
	name = "pane_swap_next",
	title = "Swap with Next Pane",
	description = "Swaps the focused pane with the next one in focus order (kitty's move_window_forward).",
	keywords = "pane swap move next forward",
	run = function(ctx)
		swap_step(ctx, 1)
	end,
})

rex.action({
	name = "pane_swap_previous",
	title = "Swap with Previous Pane",
	description = "Swaps the focused pane with the previous one in focus order (kitty's move_window_backward).",
	keywords = "pane swap move previous backward",
	run = function(ctx)
		swap_step(ctx, -1)
	end,
})
