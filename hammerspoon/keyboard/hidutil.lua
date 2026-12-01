-- Remapeos simples con hidutil: equivalen a las "simple_modifications" de
-- Karabiner. Se aplican dentro del sistema HID, antes de que cualquier
-- eventtap vea la tecla, así que no tienen latencia y siguen funcionando con
-- Secure Input. Se borran al reiniciar; Hammerspoon los vuelve a aplicar al
-- arrancar.
--
-- Los dispositivos conectados después (Bluetooth, USB) se detectan con un
-- sondeo periódico, porque hidutil solo aplica el mapeo a los servicios que
-- existen en ese momento.

local M = {}

-- Pon esto en false si el teclado interno es ANSI (tecla ` arriba del Tab):
-- los mapeos de abajo son para el ISO, donde la tecla junto a la Z reporta
-- grave_accent y la de arriba del Tab reporta non_us_backslash.
M.INTERNAL_ISO = true

local function usage(code)
	return 0x700000000 + code
end

local U = {
	caps = 0x39,
	f19 = 0x6E,
	grave = 0x35,
	non_us_backslash = 0x64,
	print_screen = 0x46,
	lshift = 0xE1,
	lalt = 0xE2,
	lcmd = 0xE3,
	ralt = 0xE6,
	rcmd = 0xE7,
}

-- Caps -> F19 en todos los teclados. El eventtap convierte F19 en hyper
-- (mantener) o F18 (tap).
local GLOBAL = { { U.caps, U.f19 } }

local DEVICES = {
	{
		name = "teclado interno",
		matching = '{"Built-In":true,"PrimaryUsagePage":1,"PrimaryUsage":6}',
		present = function(line)
			return line:find("Apple Internal Keyboard") and line:find("AppleHIDKeyboardEventDriver")
		end,
		maps = function()
			if not M.INTERNAL_ISO then
				return {}
			end
			return { { U.grave, U.lshift }, { U.non_us_backslash, U.grave } }
		end,
	},
	{
		name = "Lenovo 0x17EF/0x60E1",
		matching = '{"VendorID":0x17EF,"ProductID":0x60E1}',
		present = function(line)
			return line:find("^0x17ef%s+0x60e1%s")
		end,
		maps = function()
			return {
				{ U.lalt, U.lcmd },
				{ U.lcmd, U.lalt },
				{ U.print_screen, U.ralt },
				{ U.ralt, U.rcmd },
			}
		end,
	},
}

local function json(pairs)
	local items = {}
	for _, p in ipairs(pairs) do
		table.insert(
			items,
			string.format(
				'{"HIDKeyboardModifierMappingSrc":%d,"HIDKeyboardModifierMappingDst":%d}',
				usage(p[1]),
				usage(p[2])
			)
		)
	end
	return '{"UserKeyMapping":[' .. table.concat(items, ",") .. "]}"
end

local function args(matching, pairs)
	local list = { "property" }
	if matching then
		table.insert(list, "--matching")
		table.insert(list, matching)
	end
	table.insert(list, "--set")
	table.insert(list, json(pairs))
	return list
end

local function run(list, callback)
	local task = hs.task.new("/usr/bin/hidutil", callback, list)
	task:start()
	return task
end

-- RegistryIDs con los que ya se aplicó cada dispositivo. Si cambian, el
-- dispositivo se reconectó y hay que volver a aplicar.
local applied = {}
local timer, karabinerSeen

-- Las líneas de cada dispositivo presente en la salida de `hidutil list`
local function scan(output)
	local found, karabiner = {}, false
	for line in output:gmatch("[^\n]+") do
		if line:find("Karabiner DriverKit VirtualHIDKeyboard", 1, true) then
			karabiner = true
		end
		for _, device in ipairs(DEVICES) do
			if device.present(line) then
				found[device.name] = (found[device.name] or "") .. (line:match("^%S+%s+%S+%s+%S+%s+%S+%s+%S+%s+(%S+)") or "")
			end
		end
	end
	return found, karabiner
end

-- Aplica los mapeos por dispositivo. Ojo: si --matching no encuentra nada,
-- hidutil aplica el cambio a TODOS los servicios, por eso solo se aplica a
-- dispositivos que aparecen en `hidutil list`.
local function applyDevices(found)
	for _, device in ipairs(DEVICES) do
		local ids = found[device.name]
		if ids and applied[device.name] ~= ids then
			applied[device.name] = ids
			-- el mapeo por dispositivo reemplaza al global, así que lleva también caps
			local pairs = { table.unpack(GLOBAL) }
			for _, p in ipairs(device.maps()) do
				table.insert(pairs, p)
			end
			run(args(device.matching, pairs))
		elseif not ids then
			applied[device.name] = nil
		end
	end
end

-- true si el driver de Karabiner está cargado (y entonces este módulo sobra)
function M.karabinerActive()
	local output = hs.execute("/usr/bin/hidutil list")
	local _, karabiner = scan(output or "")
	return karabiner
end

-- onKarabinerChange se llama si el driver aparece o desaparece (dos sondeos
-- seguidos, para no reaccionar a un reinicio momentáneo de Karabiner).
function M.start(onKarabinerChange)
	-- sincrónico: el global tiene que quedar antes que los de cada dispositivo
	hs.execute("/usr/bin/hidutil property --set '" .. json(GLOBAL) .. "'")
	local output = hs.execute("/usr/bin/hidutil list") or ""
	applyDevices((scan(output)))

	timer = hs.timer.doEvery(15, function()
		run({ "list" }, function(_, stdout)
			local found, karabiner = scan(stdout or "")
			applyDevices(found)
			if karabiner then
				if karabinerSeen then
					onKarabinerChange()
				end
				karabinerSeen = true
			else
				karabinerSeen = false
			end
		end)
	end)
end

-- Con Karabiner activo se borran los mapeos: si no, el caps -> F19 global
-- también le pegaría a su teclado virtual.
function M.clear()
	hs.execute([[/usr/bin/hidutil property --set '{"UserKeyMapping":[]}']])
end

return M
