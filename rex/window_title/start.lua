-- Starts window_title.lua (names each tab after its Claude session) in the
-- background each time the config loads: when the server starts and on
-- `rex config reload`. A script is needed because Rex 1.0.1 doesn't run rex.on
-- handlers from init.lua, and the config has no timers.
--
-- The script's pid is kept in a file so a reload stops the previous copy
-- before starting the new one: always one copy, running the latest code. It
-- stops by itself when the server it listens to goes away.
--
-- No actions or keys. Loaded with require("window_title.start").

local HOME = os.getenv("HOME")
local SCRIPT = HOME .. "/.config/rex/window_title/window_title.lua"
local PIDFILE = (os.getenv("TMPDIR") or "/tmp/") .. "rex-window-title.pid"
-- The server's PATH may not include rex; Current follows Rex updates.
local REX = HOME
	.. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"

local function stop_previous()
	local f = io.open(PIDFILE, "r")
	if not f then
		return
	end
	local pid = f:read("*l")
	f:close()
	if not (pid and pid:match("^%d+$")) then
		return
	end
	-- Only kill it if the pid still belongs to this script (pids get reused).
	local ps = rex.exec({ "ps", "-p", pid, "-o", "command=" })
	if ps and ps.stdout and ps.stdout:find(SCRIPT, 1, true) then
		rex.exec({ "kill", pid })
	end
end

stop_previous()

local h, err = rex.exec.start({ REX, "do", SCRIPT, "--all" }, { detach = true })
if not h then
	rex.log("window_title: couldn't start: " .. tostring(err))
	return
end
local f = io.open(PIDFILE, "w")
if f then
	f:write(tostring(h.pid), "\n")
	f:close()
end
