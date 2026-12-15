-- The file an nvim that's already running is looking at, through its socket.
-- Used by rex/lazygit/lazygit-select.sh to open lazygit sitting on that file:
--
--   nvim -u NONE -l lazygit-current-file.lua <socket> [--range]
--
-- Prints the absolute path and exits 0. Exits 1 printing nothing when the
-- socket doesn't answer or the current buffer isn't a file on disk (terminal,
-- help, quickfix...): nothing for lazygit to select.
--
-- With --range (rex/lazygit/lazygit-history.sh, for lazygit --line-range) a
-- second line follows the path: "<start>,<end>" of the visual selection, or
-- an empty line outside visual mode. A visual mode is left, as an ex command
-- over the range would.

local sock = arg[1]
local with_range = arg[2] == "--range"

local PROBE = [[
    local with_range = ...
    -- The window being read, not a float a plugin may have left on top.
    local win = 0
    if vim.api.nvim_win_get_config(0).relative ~= '' then
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            if vim.api.nvim_win_get_config(w).relative == '' then
                win = w
                break
            end
        end
    end
    local buf = vim.api.nvim_win_get_buf(win)
    local name = vim.api.nvim_buf_get_name(buf)
    if vim.bo[buf].buftype ~= '' or name == '' then
        return ''
    end
    -- Resolved, because it's compared against the repo root git reports.
    local path = (vim.uv or vim.loop).fs_realpath(name) or name
    if not with_range then
        return path
    end
    -- The visual mode is the current window's; a float on top has it instead.
    local range = ''
    local mode = vim.api.nvim_get_mode().mode
    if win == 0 and (mode == 'v' or mode == 'V' or mode == '\22') then
        local a, b = vim.fn.line('v'), vim.fn.line('.')
        range = math.min(a, b) .. ',' .. math.max(a, b)
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<Esc>', true, false, true), 'n', false)
    end
    return path .. '\n' .. range
]]

local file = ""
if sock then
	local connected, chan = pcall(vim.fn.sockconnect, "pipe", sock, { rpc = true })
	if connected then
		local ok, res = pcall(vim.rpcrequest, chan, "nvim_exec_lua", PROBE, { with_range })
		if ok and type(res) == "string" then
			file = res
		end
		pcall(vim.fn.chanclose, chan)
	end
end

if file ~= "" then
	io.stdout:write(file, "\n")
	io.stdout:flush()
end
-- cquit, not os.exit: cquit runs nvim's normal shutdown, which removes this
-- throwaway nvim's socket.
vim.cmd("cquit " .. (file ~= "" and 0 or 1))
