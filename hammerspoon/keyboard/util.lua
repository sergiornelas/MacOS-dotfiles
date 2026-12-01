local M = {}

local NAMES = { "cmd", "ctrl", "alt", "shift", "fn" }

-- { "cmd", "shift" } -> { cmd = true, shift = true }
function M.set(list)
	local flags = {}
	for _, name in ipairs(list or {}) do
		flags[name] = true
	end
	return flags
end

-- { cmd = true, shift = true } -> { "cmd", "shift" }, el formato de newKeyEvent
function M.list(flags)
	local list = {}
	for _, name in ipairs(NAMES) do
		if flags[name] then
			table.insert(list, name)
		end
	end
	return list
end

-- true si flags tiene exactamente los modificadores de wanted, ni más ni menos.
-- Equivale a "mandatory" sin "optional" en Karabiner.
function M.exact(flags, wanted)
	for _, name in ipairs(NAMES) do
		if (flags[name] or false) ~= (wanted[name] or false) then
			return false
		end
	end
	return true
end

return M
