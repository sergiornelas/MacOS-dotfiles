-- Reemplazo de Karabiner-Elements para Macs donde su driver no se puede
-- cargar (MDM que bloquea la extensión de sistema). Si el driver de Karabiner
-- está activo, este módulo no hace nada y Karabiner sigue a cargo.
--
-- Reparto del trabajo:
--   hidutil.lua  remapeos simples por dispositivo y caps -> F19
--   este archivo tocar/mantener, hyper, traducción de modificadores
--   apps.lua     mapeos por app con el cmd derecho
--   rex.lua      session picker de Rex
--
-- Cómo funciona: un eventtap consume la tecla original y publica una nueva
-- (sintética, marcada con MARK para que el propio eventtap la deje pasar).
-- Se publica en vez de modificar el evento en sitio para que skhd, que tiene
-- su propio eventtap, vea las combinaciones hyper sin importar en qué orden
-- arrancaron los dos.
--
-- Limitaciones frente a Karabiner:
--   * Con Secure Input (campos de contraseña) macOS no entrega teclas a los
--     eventtaps: ahí solo funciona lo de hidutil. Si una tecla de
--     tocar/mantener se queda "pegada" (por ejemplo, soltaste caps dentro de
--     un campo de contraseña), tócala otra vez y se libera.
--   * El cmd derecho se ve como cmd para las apps que leen el estado global
--     del teclado en vez del evento (raro, pero existe).
--   * No distingue dispositivos: las reglas aplican a todos los teclados.

local K = require("keyboard.keys")
local util = require("keyboard.util")
local apps = require("keyboard.apps")
local rex = require("keyboard.rex")
local hidutil = require("keyboard.hidutil")

local types = hs.eventtap.event.types
local props = hs.eventtap.event.properties

local MARK = 0x4B424430 -- "KBD0"
local ALONE_TIMEOUT = 0.5 -- basic.to_if_alone_timeout_milliseconds

-- Bits de CGEventFlags que distinguen izquierda de derecha
local MASK = { lshift = 0x02, rshift = 0x04, lcmd = 0x08, rcmd = 0x10 }

local CMD = { cmd = true }
local SHIFT = { shift = true }
local HYPER = { cmd = true, ctrl = true, alt = true, shift = true }

local M = {}

-- Teclas de tocar/mantener: down, used (se presionó otra cosa encima), at
local function tapKey()
	return { down = false, used = false, at = 0 }
end

local s = {
	lcmd = tapKey(), -- tap: acento (⌥e)
	rcmd = tapKey(), -- mantener: ctrl, tap: Esc
	hyper = tapKey(), -- caps (F19 vía hidutil). mantener: hyper, tap: F18
	tab = tapKey(), -- mantener: cmd, tap: Tab
	ret = tapKey(), -- mantener: cmd, tap: Enter
	lshift = false,
	rshift = false,
	switcher = false, -- cmd sintético abajo para el app switcher (hyper+r/e)
}

-- keycode -> evento publicado al bajar, para soltar lo mismo aunque los
-- modificadores ya hayan cambiado. { code = nil } traga el keyUp.
local remapped = {}

local function now()
	return hs.timer.absoluteTime() / 1e9
end

-- App que recibe el teclado. No sirve frontmostApplication(): Spotlight es un
-- panel que no activa su proceso, y con él abierto sigue reportando la app de
-- atrás. La API de accesibilidad sí devuelve com.apple.campo.
local systemWide = hs.axuielement.systemWideElement()
-- en el elemento systemwide esto fija el timeout global de accesibilidad;
-- corto, para que una app colgada no bloquee el eventtap
systemWide:setTimeout(0.1)

local function frontBundle()
	local ok, focused = pcall(systemWide.attributeValue, systemWide, "AXFocusedApplication")
	if ok and focused then
		local app = hs.application.applicationForPID(focused:pid())
		if app then
			return app:bundleID()
		end
	end
	local app = hs.application.frontmostApplication()
	return app and app:bundleID()
end

-- frontBundle() cuesta una consulta de accesibilidad: se hace solo si alguna
-- regla la necesita, y una vez por evento
local function lazyBundle()
	local cached
	return function()
		if cached == nil then
			cached = frontBundle() or false
		end
		return cached or nil
	end
end

-- Marca como usadas las teclas de tocar/mantener que estén abajo, para que
-- al soltarlas no disparen su acción de tap.
local function markUsed(except)
	for _, name in ipairs({ "lcmd", "rcmd", "hyper", "tab", "ret" }) do
		if name ~= except and s[name].down then
			s[name].used = true
		end
	end
end

local function alone(key)
	return not key.used and now() - key.at < ALONE_TIMEOUT
end

local function press(key, except)
	markUsed(except)
	key.down, key.used, key.at = true, false, now()
end

-- Modificadores que debería llevar un evento según lo que hay abajo
local function effective(hw, raw)
	local leftCmd = s.lcmd.down or (raw & MASK.lcmd) ~= 0
	local f = {
		cmd = (hw.cmd and (leftCmd or not s.rcmd.down)) or false,
		ctrl = hw.ctrl or s.rcmd.down,
		alt = hw.alt or false,
		shift = hw.shift or false,
	}
	if s.tab.down or s.ret.down then
		f.cmd = true
	end
	if s.hyper.down then
		f = { cmd = true, ctrl = true, alt = true, shift = true }
	end
	return f
end

local function translating()
	return s.rcmd.down or s.tab.down or s.ret.down or s.hyper.down
end

local function post(code, flags, isDown)
	local ev = hs.eventtap.event.newKeyEvent(util.list(flags), code, isDown)
	ev:setProperty(props.eventSourceUserData, MARK)
	ev:post()
end

local function stroke(code, flags)
	post(code, flags, true)
	post(code, flags, false)
end

-- Modificador sintético (forma de dos argumentos de newKeyEvent)
local function postModifier(code, isDown)
	local ev = hs.eventtap.event.newKeyEvent(code, isDown)
	ev:setProperty(props.eventSourceUserData, MARK)
	ev:post()
end

-- hyper+r / hyper+e: deja cmd abajo mientras caps siga abajo, así el app
-- switcher se queda abierto; al soltar caps se suelta cmd y se elige la app.
local function switcher(back)
	if not s.switcher then
		postModifier(K.lcmd, true)
		s.switcher = true
	end
	stroke(K.tab, back and { cmd = true, shift = true } or CMD)
end

local function endSwitcher()
	postModifier(K.lcmd, false)
	s.switcher = false
end

local HYPER_RULES = {
	-- Mission Control. No se simula ctrl+↑: macOS ignora la flecha sintética
	-- (los atajos con flechas esperan las flags fn/numpad)
	[K["9"]] = {
		fn = function()
			hs.spaces.toggleMissionControl()
		end,
	},
	-- ñ (⌥n es la tecla muerta de la tilde)
	[K[";"]] = {
		fn = function()
			stroke(K.n, { alt = true })
			stroke(K.n, {})
		end,
	},
	-- ¿
	[K["/"]] = { code = K["/"], flags = { shift = true, alt = true } },
	[K.r] = {
		fn = function()
			switcher(false)
		end,
		repeatable = true,
	},
	[K.e] = {
		fn = function()
			switcher(true)
		end,
		repeatable = true,
	},
	[K.c] = { code = K.q, flags = CMD },
}

-- La acción para una tecla, en el mismo orden de prioridad que las reglas de
-- karabiner.json. nil = sin regla.
-- bid es una función (lazyBundle) que devuelve el bundle ID de la app activa
local function resolve(code, f, raw, bid)
	local action = rex.resolve(code, f, bid)
	if action then
		return action
	end
	if s.hyper.down then
		-- lo que no tiene regla sale como hyper+tecla, para skhd
		return HYPER_RULES[code] or { code = code, flags = HYPER }
	end
	-- shift izquierdo + espacio -> cmd + espacio (Spotlight)
	if code == K.space and (raw & MASK.lshift) ~= 0 and util.exact(f, SHIFT) then
		return { code = K.space, flags = CMD }
	end
	if s.rcmd.down then
		return apps.resolve(code, f, bid())
	end
	return nil
end

local function run(action, code, isRepeat)
	if action.fn then
		if not isRepeat or action.repeatable then
			action.fn()
		end
		remapped[code] = {}
		return true
	end
	if not isRepeat and action.effect then
		action.effect()
	end
	remapped[code] = { code = action.code, flags = action.flags }
	post(action.code, action.flags, true)
	return true
end

-- caps (F19)
local function onHyper(isDown)
	local h = s.hyper
	if isDown then
		if not h.down then
			press(h, "hyper")
		end
		return true
	end
	if not h.down then
		return true
	end
	h.down = false
	if s.switcher then
		endSwitcher()
	elseif alone(h) then
		-- las teclas F reales traen fn, y skhd lo exige para "f18 : ..."
		stroke(K.f18, { fn = true })
	end
	return true
end

-- Tab / Enter: mantener = cmd, tap = la tecla (con los modificadores que
-- haya, para que shift+tab siga funcionando)
local function onTapKey(name, code, ev, isDown)
	local key = s[name]
	if isDown then
		if not key.down then
			press(key, name)
		end
		return true
	end
	if not key.down then
		return false
	end
	key.down = false
	if alone(key) then
		stroke(code, effective(ev:getFlags(), ev:rawFlags()))
		if name == "ret" then
			rex.dismiss(frontBundle)
		end
	end
	return true
end

local function onKey(ev, isDown)
	local code = ev:getKeyCode()

	if code == K.f19 then
		return onHyper(isDown)
	elseif code == K.tab then
		return onTapKey("tab", code, ev, isDown)
	elseif code == K["return"] then
		return onTapKey("ret", code, ev, isDown)
	end

	if not isDown then
		local r = remapped[code]
		if not r then
			return false
		end
		remapped[code] = nil
		if r.code then
			post(r.code, r.flags, false)
		end
		return true
	end

	local isRepeat = ev:getProperty(props.keyboardEventAutorepeat) ~= 0
	if not isRepeat then
		markUsed()
	end

	local raw = ev:rawFlags()
	local f = effective(ev:getFlags(), raw)
	local action = resolve(code, f, raw, lazyBundle())
	if action then
		return run(action, code, isRepeat)
	end
	if translating() then
		return run({ code = code, flags = f }, code, isRepeat)
	end
	return false
end

local function onFlags(ev)
	local code, raw = ev:getKeyCode(), ev:rawFlags()

	if code == K.rcmd then
		local isDown, key = (raw & MASK.rcmd) ~= 0, s.rcmd
		if isDown and not key.down then
			press(key, "rcmd")
		elseif not isDown and key.down then
			key.down = false
			if alone(key) then
				stroke(K.escape, effective(ev:getFlags(), raw))
				rex.dismiss(frontBundle)
			end
		end
		-- se consume: igual que el "lazy" de Karabiner, las apps no ven el cmd
		return true
	end

	if code == K.lcmd then
		local isDown, key = (raw & MASK.lcmd) ~= 0, s.lcmd
		if isDown and not key.down then
			press(key, "lcmd")
			-- en Karabiner la regla no lleva "optional": con otro modificador
			-- abajo no hay acento
			local hw = ev:getFlags()
			key.used = hw.shift or hw.alt or hw.ctrl or translating() or false
		elseif not isDown and key.down then
			key.down = false
			if alone(key) then
				stroke(K.e, { alt = true })
			end
		end
		return false
	end

	if code == K.lshift or code == K.rshift then
		local l, r = (raw & MASK.lshift) ~= 0, (raw & MASK.rshift) ~= 0
		local pressedL = code == K.lshift and l and not s.lshift
		local pressedR = code == K.rshift and r and not s.rshift
		-- ambos shifts -> Caps Lock
		if (pressedL and s.rshift) or (pressedR and s.lshift) then
			hs.hid.capslock.toggle()
		end
		s.lshift, s.rshift = l, r
	end

	markUsed()
	return false
end

local function onKeyboard(ev)
	if ev:getProperty(props.eventSourceUserData) == MARK then
		return false
	end
	local t = ev:getType()
	if t == types.flagsChanged then
		return onFlags(ev)
	end
	return onKey(ev, t == types.keyDown)
end

local DOWN = {
	[types.leftMouseDown] = true,
	[types.rightMouseDown] = true,
	[types.otherMouseDown] = true,
}

local function onMouse(ev)
	local t = ev:getType()
	if DOWN[t] then
		markUsed()
		if t == types.leftMouseDown then
			rex.dismiss(frontBundle)
		end
	end
	if s.hyper.down then
		ev:setFlags(CMD) -- hyper + clic -> cmd + clic
	elseif translating() then
		ev:setFlags(effective(ev:getFlags(), ev:rawFlags()))
	end
	return false
end

local function reset()
	for _, name in ipairs({ "lcmd", "rcmd", "hyper", "tab", "ret" }) do
		s[name] = tapKey()
	end
	if s.switcher then
		endSwitcher()
	end
	remapped = {}
end

local keyboardTap, mouseTap, watchdog

function M.start()
	if hidutil.karabinerActive() then
		hidutil.clear()
		print("keyboard: driver de Karabiner activo, el remapeo queda en Karabiner")
		return false
	end

	hidutil.start(hs.reload)

	keyboardTap = hs.eventtap.new({ types.keyDown, types.keyUp, types.flagsChanged }, onKeyboard)
	mouseTap = hs.eventtap.new({
		types.leftMouseDown,
		types.leftMouseUp,
		types.leftMouseDragged,
		types.rightMouseDown,
		types.rightMouseUp,
		types.rightMouseDragged,
		types.otherMouseDown,
		types.otherMouseUp,
		types.otherMouseDragged,
	}, onMouse)
	keyboardTap:start()
	mouseTap:start()

	-- macOS desactiva un eventtap si su callback tarda; aquí se reactiva y se
	-- limpia el estado, que pudo perder algún keyUp mientras estaba apagado
	watchdog = hs.timer.doEvery(2, function()
		for _, tap in ipairs({ keyboardTap, mouseTap }) do
			if not tap:isEnabled() then
				print("keyboard: eventtap desactivado por macOS, reactivando")
				reset()
				tap:start()
			end
		end
	end)

	print("keyboard: Karabiner no está activo, remapeo con Hammerspoon + hidutil")
	return true
end

return M
