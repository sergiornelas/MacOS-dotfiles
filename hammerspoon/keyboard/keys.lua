-- Keycodes virtuales de macOS por posición física (layout ANSI).
--
-- Se usan códigos fijos en vez de hs.keycodes.map porque ese mapa depende de
-- la distribución activa: con un layout español, ";" ni siquiera existe. Igual
-- que en Karabiner, las reglas se refieren a la tecla física, no al carácter.

return {
	a = 0, s = 1, d = 2, f = 3, h = 4, g = 5, z = 6, x = 7, c = 8, v = 9,
	b = 11, q = 12, w = 13, e = 14, r = 15, y = 16, t = 17,
	["1"] = 18, ["2"] = 19, ["3"] = 20, ["4"] = 21, ["6"] = 22, ["5"] = 23,
	["="] = 24, ["9"] = 25, ["7"] = 26, ["-"] = 27, ["8"] = 28, ["0"] = 29,
	["]"] = 30, o = 31, u = 32, ["["] = 33, i = 34, p = 35,
	["return"] = 36, l = 37, j = 38, ["'"] = 39, k = 40, [";"] = 41,
	["\\"] = 42, [","] = 43, ["/"] = 44, n = 45, m = 46, ["."] = 47,
	tab = 48, space = 49, ["`"] = 50, delete = 51, escape = 53,

	rcmd = 54, lcmd = 55, lshift = 56, capslock = 57,
	lalt = 58, lctrl = 59, rshift = 60, ralt = 61, rctrl = 62,

	f18 = 79, f19 = 80,
	pageup = 116, pagedown = 121,
	left = 123, right = 124, down = 125, up = 126,
}
