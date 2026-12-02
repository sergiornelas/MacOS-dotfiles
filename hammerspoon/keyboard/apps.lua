-- Mapeos por app, todos con el cmd derecho mantenido (que actúa como ctrl).
-- Traducción de las reglas "Vscode", "Browser", "Slack", "Microsoft teams",
-- "Spotlight" y "Cursor IDE" de karabiner.json.
--
-- Cada regla: { tecla, destino, mods del destino, shift = true }
-- shift = true exige shift además del cmd derecho; sin él, la regla solo
-- aplica con el cmd derecho a solas.

local K = require("keyboard.keys")
local util = require("keyboard.util")

local function rules(list)
	local lookup = {}
	for _, rule in ipairs(list) do
		local from, to, mods = rule[1], rule[2], rule[3]
		assert(K[from] and K[to], "tecla desconocida en apps.lua: " .. from .. " -> " .. to)
		lookup[K[from] .. (rule.shift and ":s" or "")] = { code = K[to], flags = util.set(mods) }
	end
	return lookup
end

local digits = {}
for d = 1, 9 do
	table.insert(digits, { tostring(d), tostring(d), { "cmd" } })
end

local browser = rules({
	{ "f", "right" },
	{ "b", "left" },
	{ "n", "down" },
	{ "p", "up" },
	{ "q", "up", { "cmd" } },
	{ "q", "up", { "cmd", "shift" }, shift = true },
	{ "m", "down", { "cmd" } },
	{ "m", "down", { "cmd", "shift" }, shift = true },
	{ "t", "t", { "cmd" } },
	{ "t", "t", { "cmd", "shift" }, shift = true },
	{ "i", "tab", { "ctrl", "shift" } },
	{ "o", "tab", { "ctrl" } },
	{ "r", "r", { "cmd" } },
	{ "l", "w", { "cmd" } },
	{ ",", "pageup", { "ctrl", "shift" } },
	{ ".", "pagedown", { "ctrl", "shift" } },
	{ "j", "return" },
	{ "j", "return", { "shift" }, shift = true },
	{ "s", "f", { "cmd" } },
	{ "z", "z", { "cmd" } },
	{ "[", "left", { "alt" } },
	{ "]", "right", { "alt" } },
	{ "[", "left", { "alt", "shift" }, shift = true },
	{ "]", "right", { "alt", "shift" }, shift = true },
	{ "space", "a", { "cmd", "shift" } },
	{ "space", "i", { "cmd", "alt" }, shift = true },
	table.unpack(digits),
})

local chat = rules({
	{ "f", "right" },
	{ "b", "left" },
	{ "n", "down" },
	{ "p", "up" },
	{ "j", "return" },
	{ "j", "return", { "shift" }, shift = true },
	{ "z", "z", { "cmd" } },
	{ "[", "left", { "alt" } },
	{ "]", "right", { "alt" } },
	{ "[", "left", { "alt", "shift" }, shift = true },
	{ "]", "right", { "alt", "shift" }, shift = true },
})

local spotlight = rules({
	{ "i", "down" },
	{ "o", "up" },
	{ "j", "return" },
	{ "]", "right", { "alt" } },
	{ "[", "left", { "alt" } },
	{ "z", "z", { "cmd" } },
})

local cursor = rules({
	{ "j", "return" },
	{ "i", "tab" },
	{ "p", "p", { "cmd", "shift" }, shift = true },
	{ "n", "down" },
	{ "p", "up" },
	{ "]", "right", { "alt" } },
	{ "[", "left", { "alt" } },
})

local enter = rules({ { "j", "return" } })

-- Sin variantes con shift: cmd derecho + shift + [ / ] es ctrl+shift+[ / ],
-- que en rex/init.lua cambia de pestaña
local rex = rules({
	{ "[", "left", { "alt" } },
	{ "]", "right", { "alt" } },
})

-- Patrones de Lua equivalentes a las regex de bundle_identifiers en Karabiner
local APPS = {
	{ patterns = { "^com%.google%.Chrome", "^com%.brave%.Browser", "^org%.mozilla%.firefox" }, rules = browser },
	{ patterns = { "^com%.apple%.Safari$", "com%.microsoft%.VSCode" }, rules = enter },
	{ patterns = { "slack", "com%.microsoft%.teams2" }, rules = chat },
	-- campo: Spotlight con Apple Intelligence ("Search or Ask")
	-- Spotlight: el clásico, cuando Apple Intelligence está apagado
	{ patterns = { "^com%.apple%.campo$", "^com%.apple%.Spotlight$" }, rules = spotlight },
	{ patterns = { "com%.todesktop%.230313mzl4w4u92" }, rules = cursor },
	{ patterns = { "^com%.superlogical%.rex$" }, rules = rex },
}

local M = {}

-- Devuelve la acción para code en la app bid, o nil si no hay regla.
-- flags son los modificadores efectivos; el llamador ya verificó que el cmd
-- derecho está abajo.
function M.resolve(code, flags, bid)
	if not bid or not flags.ctrl or flags.cmd or flags.alt then
		return nil
	end
	local key = code .. (flags.shift and ":s" or "")
	for _, app in ipairs(APPS) do
		for _, pattern in ipairs(app.patterns) do
			if bid:find(pattern) then
				return app.rules[key]
			end
		end
	end
	return nil
end

return M
