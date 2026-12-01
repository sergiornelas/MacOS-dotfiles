-- Session picker de Rex: traducción de la regla "Rex: cmd+k session picker"
-- de karabiner.json.
--
-- cmd+k abre el picker y activa el modo; mientras está activo, ctrl+j elige,
-- ctrl+i / ctrl+o bajan / suben y ctrl+1..0 saltan a la sesión N. El modo se
-- apaga al elegir, con Esc (o tap del cmd derecho), con un tap de Enter o
-- con un clic.

local K = require("keyboard.keys")
local util = require("keyboard.util")

local BUNDLE = "com.superlogical.rex"
local CMD = { cmd = true }
local CTRL = { ctrl = true }

local M = { picker = false }

local function close()
	M.picker = false
end

local function open()
	M.picker = true
end

local DIGITS = {}
for d = 0, 9 do
	DIGITS[K[tostring(d)]] = true
end

function M.resolve(code, flags, bid)
	if bid ~= BUNDLE then
		return nil
	end
	if code == K.k and util.exact(flags, CMD) then
		return { code = K.k, flags = CMD, effect = open }
	end
	if not M.picker then
		return nil
	end
	if code == K.escape then
		return { code = K.escape, flags = flags, effect = close }
	end
	if util.exact(flags, CTRL) then
		if code == K.j then
			return { code = K["return"], flags = {}, effect = close }
		elseif code == K.i then
			return { code = K.n, flags = CTRL }
		elseif code == K.o then
			return { code = K.p, flags = CTRL }
		elseif DIGITS[code] then
			return { code = code, flags = CMD, effect = close }
		end
	end
	return nil
end

-- Tap de Enter, tap del cmd derecho (Esc) o clic
function M.dismiss(bid)
	if bid == BUNDLE then
		close()
	end
end

return M
